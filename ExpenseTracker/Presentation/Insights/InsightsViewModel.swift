//
//  InsightsViewModel.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Observation

struct InsightsTransactionSelection: Identifiable {
    enum Filter {
        case day(Date)
        case category(ExpenseCategory, month: Date)
    }

    let filter: Filter
    var id: String {
        switch filter {
        case .day(let date): "day-\(date.timeIntervalSinceReferenceDate)"
        case .category(let category, let month): "\(category.rawValue)-\(ExpenseRules.monthKey(month))"
        }
    }
}

struct InsightsComparisonPresentation {
    enum Direction: Equatable { case higher, lower, unchanged, noBaseline }
    let headline: String
    let detail: String
    let currentRange: String
    let previousRange: String
    let currentAmount: String
    let previousAmount: String
    let scope: String
    let direction: Direction
}

/// Projects the shared ledger into display-ready insight values without owning navigation or chart gestures.
@MainActor @Observable
final class InsightsViewModel {
    let ledger: LedgerViewModel
    private let calendar: Calendar
    private let now: () -> Date

    init(ledger: LedgerViewModel, calendar: Calendar = .current, now: @escaping () -> Date = { .now }) {
        self.ledger = ledger
        self.calendar = calendar
        self.now = now
    }

    var comparison: InsightsComparisonPresentation? {
        guard
            let value = SpendingInsights.comparison(
                expenses: ledger.actualExpenses, month: ledger.month, now: now(), calendar: calendar
            )
        else { return nil }
        let headline: String
        let detail: String
        let direction: InsightsComparisonPresentation.Direction
        if let ratio = value.changeRatio {
            let percentage = abs(ratio).formatted(.percent.precision(.fractionLength(0...1)))
            if value.differenceCents > 0 {
                headline = "\(ledger.money(value.differenceCents)) more"
                detail = "\(percentage) higher spending"
                direction = .higher
            } else if value.differenceCents < 0 {
                headline = "\(ledger.money(-value.differenceCents)) less"
                detail = "\(percentage) lower spending"
                direction = .lower
            } else {
                headline = "The same amount"
                detail = "No change in spending"
                direction = .unchanged
            }
        } else {
            headline = value.currentCents == 0 ? "A quiet stretch" : "No previous spending"
            detail =
                value.currentCents == 0
                ? "No spending in either period" : "There’s no earlier amount to compare by percentage."
            direction = .noBaseline
        }
        let scope: String
        switch value.scope {
        case .matchedDays(let count):
            scope =
                "Comparing the first \(count) \(count == 1 ? "day" : "days") of each month. Extra days stay in your month total above."
        case .fullMonths:
            scope = "Comparing both full months, including their different lengths."
        }
        return InsightsComparisonPresentation(
            headline: headline, detail: detail,
            currentRange: rangeLabel(value.currentPeriod), previousRange: rangeLabel(value.previousPeriod),
            currentAmount: ledger.money(value.currentCents),
            previousAmount: ledger.money(value.previousCents),
            scope: scope, direction: direction
        )
    }

    func dayTotal(_ date: Date) -> String {
        ledger.money(
            ExpenseRules.total(
                SpendingInsights.transactions(on: date, expenses: ledger.actualExpenses, calendar: calendar)))
    }

    func transactions(for selection: InsightsTransactionSelection) -> [Expense] {
        switch selection.filter {
        case .day(let date):
            SpendingInsights.transactions(on: date, expenses: ledger.actualExpenses, calendar: calendar)
        case .category(let category, let month):
            SpendingInsights.transactions(
                in: category, month: month, expenses: ledger.actualExpenses, calendar: calendar)
        }
    }

    func title(for selection: InsightsTransactionSelection) -> String {
        switch selection.filter {
        case .day(let date): date.formatted(.dateTime.month(.abbreviated).day())
        case .category(let category, _): category.rawValue.capitalized
        }
    }

    func subtitle(for selection: InsightsTransactionSelection) -> String {
        switch selection.filter {
        case .day(let date): date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
        case .category(_, let month): month.formatted(.dateTime.month(.wide).year())
        }
    }

    private func rangeLabel(_ period: DateInterval) -> String {
        let lastDay = calendar.date(byAdding: .day, value: -1, to: period.end) ?? period.start
        let formatter = DateIntervalFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = .current
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: period.start, to: lastDay)
    }
}
