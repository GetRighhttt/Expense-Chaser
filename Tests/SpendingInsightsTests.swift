//
//  SpendingInsightsTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Testing

@testable import ExpenseCore

struct SpendingInsightsTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    @Test func currentMonthComparesOnlyEqualElapsedDays() throws {
        let now = try date(2026, 6, 12)
        let expenses = [
            Expense(title: "Included June", cents: 500, date: try date(2026, 6, 12), category: .food),
            Expense(title: "Future June", cents: 900, date: try date(2026, 6, 13), category: .food),
            Expense(title: "Included May", cents: 1000, date: try date(2026, 5, 12), category: .food),
            Expense(title: "Later May", cents: 2000, date: try date(2026, 5, 13), category: .food),
        ]
        let comparison = try #require(
            SpendingInsights.comparison(expenses: expenses, month: now, now: now, calendar: calendar))

        #expect(comparison.currentCents == 500)
        #expect(comparison.previousCents == 1000)
        #expect(comparison.scope == .matchedDays(12))
        #expect(comparison.changeRatio == -0.5)
    }

    @Test func shorterPreviousMonthCapsBothComparedPeriods() throws {
        let now = try date(2026, 3, 31)
        let expenses = [
            Expense(title: "March match", cents: 100, date: try date(2026, 3, 28), category: .home),
            Expense(title: "Unmatched March", cents: 900, date: try date(2026, 3, 29), category: .home),
            Expense(title: "February match", cents: 200, date: try date(2026, 2, 28), category: .home),
        ]
        let comparison = try #require(
            SpendingInsights.comparison(expenses: expenses, month: now, now: now, calendar: calendar))

        #expect(comparison.scope == .matchedDays(28))
        #expect(comparison.currentCents == 100)
        #expect(comparison.previousCents == 200)
        #expect(ExpenseRules.total(ExpenseRules.inMonth(expenses, month: now, calendar: calendar)) == 1000)
        #expect(calendar.component(.day, from: comparison.currentPeriod.end) == 29)
    }

    @Test func leapYearKeepsFebruaryTwentyNinthInMatchedPeriod() throws {
        let now = try date(2024, 3, 31)
        let comparison = try #require(
            SpendingInsights.comparison(expenses: [], month: now, now: now, calendar: calendar))

        #expect(comparison.scope == .matchedDays(29))
        #expect(calendar.component(.day, from: comparison.currentPeriod.end) == 30)
        #expect(calendar.component(.month, from: comparison.previousPeriod.end) == 3)
    }

    @Test func historicalComparisonUsesFullMonthsAndExcludesNextMonthBoundary() throws {
        let now = try date(2026, 6, 12)
        let selected = try date(2026, 5, 15)
        let expenses = [
            Expense(title: "May end", cents: 300, date: try date(2026, 5, 31), category: .food),
            Expense(title: "April end", cents: 200, date: try date(2026, 4, 30), category: .food),
            Expense(
                title: "June start", cents: 900,
                date: try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 1))),
                category: .food),
        ]
        let comparison = try #require(
            SpendingInsights.comparison(expenses: expenses, month: selected, now: now, calendar: calendar))

        #expect(comparison.scope == .fullMonths)
        #expect(comparison.currentCents == 300)
        #expect(comparison.previousCents == 200)
        #expect(comparison.differenceCents == 100)
    }

    @Test func zeroBaselineHasNoPercentageAndFutureMonthHasNoComparison() throws {
        let now = try date(2026, 6, 12)
        let expenses = [Expense(title: "New spending", cents: 500, date: now, category: .food)]
        let comparison = try #require(
            SpendingInsights.comparison(expenses: expenses, month: now, now: now, calendar: calendar))

        #expect(comparison.changeRatio == nil)
        #expect(comparison.previousCents == 0)
        #expect(
            SpendingInsights.comparison(
                expenses: expenses, month: try date(2026, 7, 1), now: now, calendar: calendar) == nil)
    }

    @Test func drillDownContainsExactlyItsDayOrCategoryTransactions() throws {
        let selected = try date(2026, 6, 12)
        let food = Expense(title: "Food", cents: 500, date: selected, category: .food)
        let home = Expense(title: "Home", cents: 1000, date: selected, category: .home)
        let earlier = Expense(title: "Earlier food", cents: 200, date: try date(2026, 6, 1), category: .food)
        let prior = Expense(title: "Prior month", cents: 200, date: try date(2026, 5, 12), category: .food)
        let expenses = [food, home, earlier, prior]

        #expect(
            Set(SpendingInsights.transactions(on: selected, expenses: expenses, calendar: calendar).map(\.id))
                == Set([food.id, home.id]))
        #expect(
            Set(
                SpendingInsights.transactions(
                    in: .food, month: selected, expenses: expenses, calendar: calendar
                ).map(\.id)) == Set([food.id, earlier.id]))
    }

    @Test @MainActor func presentationAndDrillDownRecalculateAfterEditing() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let ledger = LedgerViewModel(store: ExpenseStore(url: folder.appending(path: "ledger.sqlite")))
        await ledger.load()
        let now = try date(2026, 6, 12)
        ledger.month = now
        let insights = InsightsViewModel(ledger: ledger, calendar: calendar, now: { now })
        var expense = Expense(title: "Coffee", cents: 100, date: now, category: .food)

        #expect(await ledger.save(expense))
        let selection = InsightsTransactionSelection(filter: .category(.food, month: now))

        #expect(insights.transactions(for: selection).map(\.id) == [expense.id])
        #expect(insights.comparison?.currentAmount == ledger.money(100))
        #expect(insights.comparison?.direction == .noBaseline)
        expense.category = .shopping
        expense.cents = 300
        #expect(await ledger.save(expense))
        #expect(insights.transactions(for: selection).isEmpty)
        #expect(insights.comparison?.currentAmount == ledger.money(300))
    }

    @Test @MainActor func comparisonRangesUseCompleteDates() throws {
        let now = try date(2026, 6, 12)
        let ledger = LedgerViewModel()
        ledger.month = now
        let insights = InsightsViewModel(ledger: ledger, calendar: calendar, now: { now })
        let comparison = try #require(insights.comparison)

        #expect(!comparison.currentRange.contains("day:"))
        #expect(!comparison.previousRange.contains("day:"))
        #expect(comparison.currentRange.contains("2026"))
        #expect(comparison.previousRange.contains("2026"))
    }

}
