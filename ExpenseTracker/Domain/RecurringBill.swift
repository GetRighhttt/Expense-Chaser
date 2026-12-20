//
//  RecurringBill.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

/// A schedule is a forecast until one of its occurrences is confirmed paid.
struct RecurringBill: Identifiable, Equatable {
    var id: UUID
    var title: String
    var cents: Int
    var category: ExpenseCategory
    var frequency: BillFrequency
    var anchorDate: Date
    var nextDueDate: Date
    var isPaused: Bool

    init(
        id: UUID = UUID(), title: String, cents: Int, category: ExpenseCategory,
        frequency: BillFrequency, anchorDate: Date, nextDueDate: Date? = nil, isPaused: Bool = false,
        calendar: Calendar = .current
    ) {
        self.id = id
        self.title = title
        self.cents = cents
        self.category = category
        self.frequency = frequency
        self.anchorDate = calendar.startOfDay(for: anchorDate)
        self.nextDueDate = calendar.startOfDay(for: nextDueDate ?? anchorDate)
        self.isPaused = isPaused
    }

    /// The identity stays unchanged by payment amount, payment date or a pause.
    var occurrenceID: String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: nextDueDate)
        return "\(id.uuidString):\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}

enum BillFrequency: String, CaseIterable, Identifiable {
    case weekly, monthly, yearly
    var id: Self { self }
}

/// A nil expense ID records a skipped occurrence without inventing actual spending.
struct BillSettlement: Identifiable, Equatable {
    let id: String
    let billID: UUID
    let dueDate: Date
    let expenseID: UUID?

    init(id: String, billID: UUID, dueDate: Date, expenseID: UUID? = nil) {
        self.id = id
        self.billID = billID
        self.dueDate = dueDate
        self.expenseID = expenseID
    }
}

enum RecurringBillRules {
    static func isValid(_ bill: RecurringBill) -> Bool {
        !bill.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && bill.cents > 0 && bill.cents <= ExpenseRules.maximumCents
            && bill.anchorDate.timeIntervalSinceReferenceDate.isFinite
            && bill.nextDueDate.timeIntervalSinceReferenceDate.isFinite
            && bill.nextDueDate >= bill.anchorDate
    }

    /// Monthly/yearly schedules keep the original calendar day instead of drifting after a short month.
    static func nextDueDate(for bill: RecurringBill, calendar: Calendar = .current) -> Date? {
        guard isValid(bill) else { return nil }

        let due = calendar.startOfDay(for: bill.nextDueDate)
        switch bill.frequency {
        case .weekly:
            return calendar.date(byAdding: .day, value: 7, to: due)
        case .monthly:
            guard
                let month = calendar.dateInterval(of: .month, for: due)?.start,
                let nextMonth = calendar.date(byAdding: .month, value: 1, to: month)
            else {
                return nil
            }

            return anchoredDay(
                calendar.component(.day, from: bill.anchorDate), in: nextMonth, calendar: calendar)
        case .yearly:
            let anchor = calendar.dateComponents([.month, .day], from: bill.anchorDate)
            let year = calendar.component(.year, from: due) + 1
            guard
                let month = anchor.month,
                let day = anchor.day,
                let nextMonth = calendar.date(from: DateComponents(year: year, month: month, day: 1))
            else {
                return nil
            }

            return anchoredDay(day, in: nextMonth, calendar: calendar)
        }
    }

    static func isOverdue(_ bill: RecurringBill, today: Date = .now, calendar: Calendar = .current) -> Bool {
        !bill.isPaused && calendar.startOfDay(for: bill.nextDueDate) < calendar.startOfDay(for: today)
    }

    static func isDueToday(_ bill: RecurringBill, today: Date = .now, calendar: Calendar = .current) -> Bool {
        !bill.isPaused && calendar.isDate(bill.nextDueDate, inSameDayAs: today)
    }

    private static func anchoredDay(_ day: Int, in month: Date, calendar: Calendar) -> Date? {
        guard let days = calendar.range(of: .day, in: .month, for: month) else { return nil }

        return calendar.date(byAdding: .day, value: min(day, days.count) - 1, to: month)
    }
}
