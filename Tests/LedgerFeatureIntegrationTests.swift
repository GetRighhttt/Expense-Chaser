//
//  LedgerFeatureIntegrationTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Testing

@testable import ExpenseCore

struct LedgerFeatureIntegrationTests {
    @Test @MainActor func firstVersionArchiveUpgradesWithoutLosingRecords() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let date = Calendar.current.startOfDay(for: .now)
        let identifier = UUID()
        let oldArchive: [String: Any] = [
            "version": 1,
            "expenses": [
                [
                    "id": identifier.uuidString, "title": "Original coffee", "cents": 499,
                    "date": date.timeIntervalSinceReferenceDate, "category": "food",
                ]
            ],
            "budgets": [ExpenseRules.monthKey(date): 50_000],
        ]
        let url = folder.appending(path: "ledger.sqlite")
        let legacyURL = folder.appending(path: "ledger.json")
        let original = try JSONSerialization.data(withJSONObject: oldArchive)
        try original.write(to: legacyURL)
        let store = ExpenseStore(url: url)
        let model = LedgerViewModel(store: store)
        await model.load()

        #expect(model.phase == .ready)
        #expect(model.expenses.first?.id == identifier)
        #expect(model.total == 499)
        #expect(model.budget == 50_000)
        #expect(model.bills.isEmpty)
        #expect(await model.setMonthlyBudget(overall: 50_000, categories: [.food: 15_000]))
        let reopened = LedgerViewModel(store: store)
        await reopened.load()

        #expect(reopened.expenses == model.expenses)
        #expect(reopened.categoryBudgets == [.food: 15_000])
        #expect(try Data(contentsOf: legacyURL) == original)
        #expect(try Data(contentsOf: url).prefix(16) == Data("SQLite format 3\0".utf8))
    }

    @Test @MainActor func limitsAreIndependentAndCopyDoesNotCountThemAsSpending() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let model = LedgerViewModel(store: ExpenseStore(url: folder.appending(path: "ledger.sqlite")))
        await model.load()

        #expect(await model.setMonthlyBudget(overall: 50_000, categories: [.food: 10_000, .home: 20_000]))
        let previous = model.month
        model.shiftMonth(1)

        #expect(model.categoryBudgets.isEmpty)
        #expect(await model.copyPreviousMonthBudget())
        #expect(model.budget == 50_000)
        #expect(model.categoryBudgets[.food] == 10_000)
        #expect(model.total == 0)
        #expect(await model.setMonthlyBudget(overall: nil, categories: [.food: 12_000]))
        model.month = previous
        #expect(model.budget == 50_000)
        #expect(model.categoryBudgets[.food] == 10_000)
        #expect(await model.setMonthlyBudget(overall: nil, categories: [:]))
        #expect(model.budget == nil && model.categoryBudgets.isEmpty)
    }

    @Test @MainActor func confirmedPaymentAndOccurrenceAdvancePersistTogether() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ExpenseStore(url: folder.appending(path: "ledger.sqlite"))
        let model = LedgerViewModel(store: store)
        await model.load()

        #expect(await model.setMonthlyBudget(overall: 50_000, categories: [.home: 25_000]))
        let today = Calendar.current.startOfDay(for: .now)
        let bill = RecurringBill(
            title: "Internet", cents: 6000, category: .home, frequency: .monthly, anchorDate: today)
        #expect(await model.saveBill(bill))
        #expect(model.total == 0)
        #expect(await model.markBillPaid(bill, cents: 5500, date: today))
        #expect(await model.markBillPaid(bill, cents: 5500, date: today) == false)
        #expect(model.expenses.count == 1)
        #expect(model.total == 5500)
        #expect(model.billSettlements.count == 1)
        #expect(model.billSettlements.first?.expenseID == model.expenses.first?.id)
        #expect(model.bills.first?.nextDueDate == RecurringBillRules.nextDueDate(for: bill))
        let reopened = LedgerViewModel(store: store)
        await reopened.load()

        #expect(reopened.bills == model.bills)
        #expect(reopened.billSettlements == model.billSettlements)
        #expect(reopened.expenses == model.expenses)
        #expect(reopened.categoryBudgets == [.home: 25_000])
    }

    @Test @MainActor func skipPauseAndFailedPaymentNeverInventSpending() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let model = LedgerViewModel(store: ExpenseStore(url: folder.appending(path: "ledger.sqlite")))
        await model.load()
        let today = Calendar.current.startOfDay(for: .now)
        let bill = RecurringBill(
            title: "Gym", cents: 3000, category: .leisure, frequency: .weekly, anchorDate: today)
        #expect(await model.saveBill(bill))
        #expect(await model.skipBill(bill))
        #expect(model.total == 0 && model.expenses.isEmpty)
        #expect(model.billSettlements.first?.expenseID == nil)
        let advanced = try #require(model.bills.first)

        #expect(await model.setBillPaused(advanced, isPaused: true))
        let paused = try #require(model.bills.first)

        #expect(await model.markBillPaid(paused, cents: 3000, date: today) == false)
        #expect(await model.setBillPaused(paused, isPaused: false))
        let resumed = try #require(model.bills.first)
        let history = model.billSettlements
        let readOnly = LedgerViewModel(
            store: ExpenseStore(url: folder.appending(path: "ledger.sqlite"), readOnly: true))
        await readOnly.load()

        #expect(await readOnly.markBillPaid(resumed, cents: 3000, date: today) == false)
        #expect(readOnly.bills.first == resumed)
        #expect(readOnly.billSettlements == history)
        #expect(readOnly.expenses.isEmpty)
    }

    @Test func nonGregorianMonthKeysIdentifyDistinctPeriods() throws {
        var calendar = Calendar(identifier: .islamicCivil)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let start = try #require(calendar.date(from: DateComponents(year: 1448, month: 1, day: 1)))
        let dates = try (0..<30).map { try #require(calendar.date(byAdding: .month, value: $0, to: start)) }
        let keys = dates.map { ExpenseRules.monthKey($0, calendar: calendar) }

        #expect(Set(keys).count == dates.count)
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let oldKeys = dates.map { ExpenseRules.monthKey($0, calendar: gregorian) }

        #expect(Set(oldKeys).count < dates.count)
    }

    @Test func civilRebasingKeepsLeapDayWhenTravelingWest() throws {
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let chicago = try #require(TimeZone(identifier: "America/Chicago"))
        var source = Calendar(identifier: .gregorian)
        source.timeZone = tokyo
        var destination = Calendar(identifier: .gregorian)
        destination.timeZone = chicago
        let date = try #require(source.date(from: DateComponents(year: 2028, month: 2, day: 29)))
        let rebased = LedgerDate.rebased(date, from: tokyo, to: chicago)

        #expect(
            destination.dateComponents([.year, .month, .day], from: rebased)
                == DateComponents(year: 2028, month: 2, day: 29))
    }

    @Test func snapshotUsesItsCapturedTimeZoneForEveryCivilRecord() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let zone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 1)))
        let expense = Expense(title: "Travel", cents: 500, date: day, category: .transport)
        let bill = RecurringBill(
            title: "Phone", cents: 6000, category: .home, frequency: .monthly, anchorDate: day,
            calendar: calendar)
        let settlement = BillSettlement(
            id: bill.occurrenceID, billID: bill.id, dueDate: day, expenseID: expense.id)
        let url = folder.appending(path: "ledger.sqlite")
        try await ExpenseStore(url: url).save(
            LedgerSnapshot(expenses: [expense], bills: [bill], billSettlements: [settlement], timeZone: zone))
        let reopened = try await ExpenseStore(url: url).load()
        let expected = DateComponents(year: 2026, month: 12, day: 1)
        let current = Calendar(identifier: .gregorian)
        let dates =
            reopened.expenses.map(\.date) + reopened.bills.flatMap { [$0.anchorDate, $0.nextDueDate] }
            + reopened.billSettlements.map(\.dueDate)
        #expect(dates.count == 4)
        for date in dates { #expect(current.dateComponents([.year, .month, .day], from: date) == expected) }
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "ledger.json").path))
    }

}
