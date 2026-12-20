//
//  Expense.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

struct Expense: Identifiable, Equatable {
    var id = UUID()
    var title: String
    var cents: Int
    var date: Date
    var category: ExpenseCategory
    var place: ExpensePlace?
}

struct ExpensePlace: Equatable {
    var name: String
    var latitude: Double
    var longitude: Double
}

enum ExpenseCategory: String, CaseIterable, Identifiable {
    case food, shopping, transport, home, leisure, other
    var id: Self { self }

}

enum ExpenseRules {
    static let maximumCents = 99_999_999_900

    static func isValid(_ expense: Expense) -> Bool {
        !expense.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && expense.cents > 0
            && expense.cents <= maximumCents && expense.date.timeIntervalSinceReferenceDate.isFinite
    }

    static func isPlanned(_ expense: Expense, asOf date: Date = .now, calendar: Calendar = .current) -> Bool {
        calendar.compare(expense.date, to: date, toGranularity: .day) == .orderedDescending
    }

    static func actual(_ expenses: [Expense], asOf date: Date = .now, calendar: Calendar = .current)
        -> [Expense]
    {
        expenses.filter { !isPlanned($0, asOf: date, calendar: calendar) }
    }

    static func total(_ expenses: [Expense]) -> Int { expenses.reduce(0) { $0 + $1.cents } }

    static func monthKey(_ month: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.era, .year, .month, .isLeapMonth], from: month)
        let key = "\(parts.year ?? 0)-\(parts.month ?? 0)"
        // Preserve existing Gregorian keys; other calendars need their own period identity.
        if calendar.identifier == .gregorian { return key }
        return "\(calendar.identifier):\(parts.era ?? 0):\(key):\(parts.isLeapMonth == true ? 1 : 0)"
    }

    static func categoryTotals(_ expenses: [Expense]) -> [(category: ExpenseCategory, cents: Int)] {
        ExpenseCategory.allCases.map { category in
            (category, total(expenses.filter { $0.category == category }))
        }.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
    }

    static func dailyTotals(_ expenses: [Expense], month: Date, calendar: Calendar = .current) -> [(
        day: Date, cents: Int
    )] {
        guard
            let interval = calendar.dateInterval(of: .month, for: month),
            let days = calendar.range(of: .day, in: .month, for: month)
        else {
            return []
        }

        let totals = Dictionary(grouping: expenses) { calendar.startOfDay(for: $0.date) }.mapValues(total)
        return days.compactMap { day in
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: interval.start) else {
                return nil
            }

            return (date, totals[date] ?? 0)
        }
    }

    static func cents(from input: String, locale: Locale = .current) -> Int? {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        let separator = formatter.decimalSeparator ?? "."
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.components(separatedBy: separator)
        guard
            parts.count <= 2,
            parts.allSatisfy({ $0.allSatisfy({ $0.isASCII && $0.isNumber }) }),
            parts.first?.isEmpty == false,
            parts.count == 1 || (parts[1].count <= 2 && !parts[1].isEmpty),
            let number = Decimal(
                string: trimmed.replacingOccurrences(of: separator, with: "."),
                locale: Locale(identifier: "en_US_POSIX")),
            number > 0,
            number <= 999_999_999
        else {
            return nil
        }

        return NSDecimalNumber(decimal: number * 100).intValue
    }

    static func inMonth(_ expenses: [Expense], month: Date, calendar: Calendar = .current)
        -> [Expense]
    {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [] }

        return expenses.filter { $0.date >= interval.start && $0.date < interval.end }
    }
}
