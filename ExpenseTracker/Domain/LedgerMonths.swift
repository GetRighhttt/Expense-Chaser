//
//  LedgerMonths.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

enum LedgerMonths {
    static func available(
        expenses: [Expense], bills: [RecurringBill], budgetKeys: [String], today: Date,
        calendar: Calendar = .current
    ) -> [Date] {
        var dates = expenses.map(\.date) + bills.filter { !$0.isPaused }.map(\.nextDueDate) + [today]
        dates += budgetKeys.compactMap { date(from: $0, calendar: calendar) }
        return Set(dates.compactMap { calendar.dateInterval(of: .month, for: $0)?.start }).sorted()
    }

    private static func date(from key: String, calendar: Calendar) -> Date? {
        var components = DateComponents(day: 1)
        let parts: [Substring]
        if calendar.identifier == .gregorian {
            parts = key.split(separator: "-")
        } else {
            let identity = key.split(separator: ":")
            guard
                identity.count == 4,
                identity[0] == String(describing: calendar.identifier),
                let era = Int(identity[1])
            else {
                return nil
            }
            components.era = era
            components.isLeapMonth = identity[3] == "1"
            parts = identity[2].split(separator: "-")
        }
        guard
            parts.count == 2,
            let year = Int(parts[0]),
            let month = Int(parts[1])
        else {
            return nil
        }
        components.year = year
        components.month = month
        return calendar.date(from: components)
    }
}
