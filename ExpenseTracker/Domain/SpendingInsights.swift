//
//  SpendingInsights.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

/// Half-open periods keep a transaction on the next month's first day out of the prior period.
struct SpendingComparison: Equatable {
    enum Scope: Equatable {
        case matchedDays(Int)
        case fullMonths
    }

    let currentPeriod: DateInterval
    let previousPeriod: DateInterval
    let currentCents: Int
    let previousCents: Int
    let scope: Scope

    var differenceCents: Int { currentCents - previousCents }
    var changeRatio: Double? {
        guard previousCents > 0 else { return nil }

        return Double(differenceCents) / Double(previousCents)
    }
}

enum SpendingInsights {
    /// Current months use equal elapsed-day counts, capped to the prior month's length.
    /// Completed months compare their full calendar months; future months have no comparison yet.
    static func comparison(
        expenses: [Expense], month: Date, now: Date = .now, calendar: Calendar = .current
    ) -> SpendingComparison? {
        guard
            let selectedMonth = calendar.dateInterval(of: .month, for: month),
            let currentMonth = calendar.dateInterval(of: .month, for: now),
            selectedMonth.start <= currentMonth.start,
            let previousDate = calendar.date(byAdding: .month, value: -1, to: selectedMonth.start),
            let previousMonth = calendar.dateInterval(of: .month, for: previousDate)
        else {
            return nil
        }

        let currentPeriod: DateInterval
        let previousPeriod: DateInterval
        let scope: SpendingComparison.Scope
        if selectedMonth.start == currentMonth.start {
            guard let previousDays = calendar.range(of: .day, in: .month, for: previousDate) else {
                return nil
            }

            let elapsedDays = calendar.component(.day, from: now)
            let matchedDays = min(elapsedDays, previousDays.count)
            guard
                let currentEnd = calendar.date(byAdding: .day, value: matchedDays, to: selectedMonth.start),
                let previousEnd = calendar.date(byAdding: .day, value: matchedDays, to: previousMonth.start)
            else {
                return nil
            }
            currentPeriod = DateInterval(start: selectedMonth.start, end: currentEnd)
            previousPeriod = DateInterval(start: previousMonth.start, end: previousEnd)
            scope = .matchedDays(matchedDays)
        } else {
            currentPeriod = selectedMonth
            previousPeriod = previousMonth
            scope = .fullMonths
        }
        return SpendingComparison(
            currentPeriod: currentPeriod,
            previousPeriod: previousPeriod,
            currentCents: total(expenses, within: currentPeriod),
            previousCents: total(expenses, within: previousPeriod),
            scope: scope
        )
    }

    static func transactions(
        on day: Date, expenses: [Expense], calendar: Calendar = .current
    ) -> [Expense] {
        expenses.filter { calendar.isDate($0.date, inSameDayAs: day) }.sorted { $0.date > $1.date }
    }

    static func transactions(
        in category: ExpenseCategory, month: Date, expenses: [Expense], calendar: Calendar = .current
    ) -> [Expense] {
        ExpenseRules.inMonth(expenses, month: month, calendar: calendar)
            .filter { $0.category == category }.sorted { $0.date > $1.date }
    }

    private static func total(_ expenses: [Expense], within period: DateInterval) -> Int {
        ExpenseRules.total(expenses.filter { $0.date >= period.start && $0.date < period.end })
    }
}
