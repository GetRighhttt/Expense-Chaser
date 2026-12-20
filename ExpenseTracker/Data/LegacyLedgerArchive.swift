//
//  LegacyLedgerArchive.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

/// Reads the earlier JSON ledger only for the one-time Core Data import.
enum LegacyLedgerReader {
    /// Decodes version 1 or 2 JSON and validates identities, money, categories, and bill links.
    ///
    /// This reader never changes the source file. Missing fields introduced in version 2 receive
    /// empty defaults, while unsupported versions and invalid records stop the import.
    /// - Returns: A domain snapshot whose civil dates use the current device time zone.
    /// - Throws: File-reading, JSON-decoding, or corrupt-data errors.
    static func load(from url: URL) throws -> LedgerSnapshot {
        let archive = try JSONDecoder().decode(LedgerArchive.self, from: Data(contentsOf: url))
        guard (1...2).contains(archive.version) else { throw CocoaError(.coderReadCorrupt) }

        let timeZone = TimeZone.current
        let expenses = try archive.expenses.map { try $0.expense(timeZone: timeZone) }
        guard
            Set(expenses.map(\.id)).count == expenses.count,
            archive.budgets.values.allSatisfy({ $0 > 0 && $0 <= ExpenseRules.maximumCents })
        else {
            throw CocoaError(.coderReadCorrupt)
        }

        let categoryLimits = try archive.categoryBudgetLimits.mapValues { limits in
            try Dictionary(
                uniqueKeysWithValues: limits.map { name, cents in
                    guard
                        let category = ExpenseCategory(rawValue: name),
                        cents > 0,
                        cents <= ExpenseRules.maximumCents
                    else {
                        throw CocoaError(.coderReadCorrupt)
                    }
                    return (category, cents)
                })
        }
        let bills = try archive.bills.map { try $0.bill(timeZone: timeZone) }
        let settlements = try archive.billSettlements.map { try $0.settlement(timeZone: timeZone) }
        guard
            Set(bills.map(\.id)).count == bills.count,
            Set(settlements.map(\.id)).count == settlements.count,
            settlements.allSatisfy({ settlement in bills.contains { $0.id == settlement.billID } })
        else {
            throw CocoaError(.coderReadCorrupt)
        }

        return LedgerSnapshot(
            expenses: expenses, budgets: archive.budgets, categoryBudgetLimits: categoryLimits, bills: bills,
            billSettlements: settlements, timeZone: timeZone)
    }
}

/// The legacy JSON envelope, retaining earlier field names for migration compatibility.
struct LedgerArchive: Codable {
    var version = 2
    var expenses: [ExpenseRecord]
    var budgets: [String: Int]
    var categoryBudgetLimits: [String: [String: Int]]
    var bills: [RecurringBillRecord]
    var billSettlements: [BillSettlementRecord]

    init(
        expenses: [ExpenseRecord], budgets: [String: Int], categoryBudgetLimits: [String: [String: Int]],
        bills: [RecurringBillRecord], billSettlements: [BillSettlementRecord]
    ) {
        self.expenses = expenses
        self.budgets = budgets
        self.categoryBudgetLimits = categoryBudgetLimits
        self.bills = bills
        self.billSettlements = billSettlements
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        expenses = try container.decode([ExpenseRecord].self, forKey: .expenses)
        budgets = try container.decode([String: Int].self, forKey: .budgets)
        categoryBudgetLimits =
            try container.decodeIfPresent([String: [String: Int]].self, forKey: .categoryBudgetLimits) ?? [:]
        bills = try container.decodeIfPresent([RecurringBillRecord].self, forKey: .bills) ?? []
        billSettlements =
            try container.decodeIfPresent([BillSettlementRecord].self, forKey: .billSettlements) ?? []
    }
}

/// A legacy schedule record with date-only anchor and next-occurrence components.
struct RecurringBillRecord: Codable {
    let id: UUID
    let title: String
    let cents: Int
    let category: String
    let frequency: String
    let anchorDay: CivilDay
    let nextDueDay: CivilDay
    let isPaused: Bool

    init(_ bill: RecurringBill, timeZone: TimeZone) {
        id = bill.id
        title = bill.title
        cents = bill.cents
        category = bill.category.rawValue
        frequency = bill.frequency.rawValue
        anchorDay = CivilDay(bill.anchorDate, timeZone: timeZone)
        nextDueDay = CivilDay(bill.nextDueDate, timeZone: timeZone)
        isPaused = bill.isPaused
    }

    /// Restores and validates a schedule using the supplied zone for its civil dates.
    func bill(timeZone: TimeZone) throws -> RecurringBill {
        guard
            let category = ExpenseCategory(rawValue: category),
            let frequency = BillFrequency(rawValue: frequency),
            let anchor = anchorDay.date(in: timeZone),
            let due = nextDueDay.date(in: timeZone)
        else {
            throw CocoaError(.coderReadCorrupt)
        }

        let bill = RecurringBill(
            id: id, title: title, cents: cents, category: category, frequency: frequency, anchorDate: anchor,
            nextDueDate: due, isPaused: isPaused,
            calendar: {
                var calendar = Calendar.current
                calendar.timeZone = timeZone
                return calendar
            }())
        guard RecurringBillRules.isValid(bill) else { throw CocoaError(.coderReadCorrupt) }

        return bill
    }
}

/// Legacy occurrence history; the expense ID may outlive the expense itself.
struct BillSettlementRecord: Codable {
    let id: String
    let billID: UUID
    let dueDay: CivilDay
    let expenseID: UUID?

    init(_ settlement: BillSettlement, timeZone: TimeZone) {
        id = settlement.id
        billID = settlement.billID
        dueDay = CivilDay(settlement.dueDate, timeZone: timeZone)
        expenseID = settlement.expenseID
    }

    /// Restores occurrence history, rejecting an invalid due date.
    func settlement(timeZone: TimeZone) throws -> BillSettlement {
        guard let due = dueDay.date(in: timeZone) else { throw CocoaError(.coderReadCorrupt) }

        return BillSettlement(id: id, billID: billID, dueDate: due, expenseID: expenseID)
    }
}

/// Persist civil dates, not midnight timestamps that can move to another day when traveling.
struct ExpenseRecord: Codable {
    var id: UUID
    var title: String
    var cents: Int
    var day: CivilDay
    var category: String
    var place: PlaceRecord?

    init(_ expense: Expense, timeZone: TimeZone) {
        id = expense.id
        title = expense.title
        cents = expense.cents
        day = CivilDay(expense.date, timeZone: timeZone)
        category = expense.category.rawValue
        place = expense.place.map(PlaceRecord.init)
    }

    private enum CodingKeys: String, CodingKey { case id, title, cents, day, date, category, place }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        cents = try container.decode(Int.self, forKey: .cents)
        category = try container.decode(String.self, forKey: .category)
        place = try container.decodeIfPresent(PlaceRecord.self, forKey: .place)
        if let storedDay = try container.decodeIfPresent(CivilDay.self, forKey: .day) {
            day = storedDay
        } else {
            // Read the timestamp format from the first development build.
            day = CivilDay(try container.decode(Date.self, forKey: .date))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(cents, forKey: .cents)
        try container.encode(day, forKey: .day)
        try container.encode(category, forKey: .category)
        try container.encodeIfPresent(place, forKey: .place)
    }

    /// Restores an expense from civil components or its original version 1 timestamp.
    func expense(timeZone: TimeZone) throws -> Expense {
        guard let category = ExpenseCategory(rawValue: category), let date = day.date(in: timeZone) else {
            throw CocoaError(.coderReadCorrupt)
        }

        let expense = Expense(
            id: id, title: title, cents: cents, date: date, category: category, place: try place?.place())
        guard ExpenseRules.isValid(expense) else { throw CocoaError(.coderReadCorrupt) }

        return expense
    }
}

/// Gregorian date components shared by legacy migration and SQLite mapping.
struct CivilDay: Codable {
    let year: Int
    let month: Int
    let day: Int

    /// Retains raw components; validation occurs when reconstructing the date.
    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Extracts Gregorian components in the zone that gave the date its calendar-day meaning.
    init(_ date: Date, timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 0
        month = parts.month ?? 0
        day = parts.day ?? 0
    }

    /// Reconstructs local midnight, returning nil if the components do not round-trip exactly.
    func date(in timeZone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = DateComponents(year: year, month: month, day: day)
        guard
            let date = calendar.date(from: components),
            calendar.dateComponents([.year, .month, .day], from: date) == components
        else {
            return nil
        }

        return date
    }
}

/// Legacy merchant coordinates, decoded without requiring MapKit in the data layer.
struct PlaceRecord: Codable {
    let name: String
    let latitude: Double
    let longitude: Double

    init(_ place: ExpensePlace) {
        name = place.name
        latitude = place.latitude
        longitude = place.longitude
    }

    /// Restores a merchant location after validating finite coordinates and their bounds.
    func place() throws -> ExpensePlace {
        guard
            latitude.isFinite,
            longitude.isFinite,
            (-90...90).contains(latitude),
            (-180...180).contains(longitude)
        else {
            throw CocoaError(.coderReadCorrupt)
        }

        return ExpensePlace(name: name, latitude: latitude, longitude: longitude)
    }
}
