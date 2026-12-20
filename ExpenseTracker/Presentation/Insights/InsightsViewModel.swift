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
        else {
            return nil
        }

        let summary = comparisonSummary(for: value)
        return InsightsComparisonPresentation(
            headline: summary.headline, detail: summary.detail,
            currentRange: rangeLabel(value.currentPeriod), previousRange: rangeLabel(value.previousPeriod),
            currentAmount: ledger.money(value.currentCents),
            previousAmount: ledger.money(value.previousCents),
            scope: scopeLabel(value.scope), direction: summary.direction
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

    /// Formats the spending-change headline, detail, and direction.
    private func comparisonSummary(for value: SpendingComparison) -> (
        headline: String, detail: String, direction: InsightsComparisonPresentation.Direction
    ) {
        guard let ratio = value.changeRatio else {
            return (
                value.currentCents == 0 ? "A quiet stretch" : "No previous spending",
                value.currentCents == 0
                    ? "No spending in either period" : "There’s no earlier amount to compare by percentage.",
                .noBaseline
            )
        }

        let percentage = abs(ratio).formatted(.percent.precision(.fractionLength(0...1)))
        if value.differenceCents > 0 {
            return ("\(ledger.money(value.differenceCents)) more", "\(percentage) higher spending", .higher)
        } else if value.differenceCents < 0 {
            return ("\(ledger.money(-value.differenceCents)) less", "\(percentage) lower spending", .lower)
        } else {
            return ("The same amount", "No change in spending", .unchanged)
        }
    }

    private func scopeLabel(_ scope: SpendingComparison.Scope) -> String {
        switch scope {
        case .matchedDays(let count):
            "Comparing the first \(count) \(count == 1 ? "day" : "days") of each month. Extra days stay in your month total above."
        case .fullMonths:
            "Comparing both full months, including their different lengths."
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
