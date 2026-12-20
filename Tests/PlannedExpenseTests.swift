//
//  PlannedExpenseTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Testing

@testable import ExpenseCore

struct PlannedExpenseTests {
    @Test @MainActor func userPlanBecomesActualOnItsDateAndSurvivesRelaunch() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let calendar = Calendar.current
        var today = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 12)))
        let due = try #require(calendar.date(from: DateComponents(year: 2027, month: 2, day: 3)))
        let url = folder.appending(path: "ledger.sqlite")
        let model = LedgerViewModel(store: ExpenseStore(url: url), now: { today })
        await model.load()

        #expect(model.previousMonth == nil)
        #expect(model.nextMonth == nil)
        let expense = Expense(title: "Trip", cents: 12345, date: due, category: .leisure)

        #expect(await model.save(expense))
        #expect(model.total == 0)
        #expect(model.plannedMonthExpenses == [expense])
        #expect(model.previousMonth != nil)
        model.goToPreviousMonth()

        #expect(model.nextMonth == calendar.dateInterval(of: .month, for: due)?.start)
        model.goToNextMonth()
        today = due
        model.refreshDate()

        #expect(model.total == 12345)
        #expect(model.plannedMonthExpenses.isEmpty)
        model.refreshDate()

        #expect(model.expenses.count == 1)
        let reopened = LedgerViewModel(store: ExpenseStore(url: url), now: { due })
        await reopened.load()

        #expect(reopened.total == 12345)
        #expect(reopened.expenses == [expense])
    }

    @Test func fullLegacyLedgerMigratesOnceWithoutResurrectingDeletedExpenses() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let day = Calendar.current.startOfDay(for: .now)
        let expense = Expense(title: "Rent", cents: 120000, date: day, category: .home)
        let bill = RecurringBill(
            title: "Rent", cents: 120000, category: .home,
            frequency: .monthly, anchorDate: day)
        let settlement = BillSettlement(
            id: bill.occurrenceID, billID: bill.id,
            dueDate: day, expenseID: expense.id)
        let key = ExpenseRules.monthKey(day)
        let archive = LedgerArchive(
            expenses: [ExpenseRecord(expense, timeZone: .current)],
            budgets: [key: 200000], categoryBudgetLimits: [key: ["home": 150000]],
            bills: [RecurringBillRecord(bill, timeZone: .current)],
            billSettlements: [BillSettlementRecord(settlement, timeZone: .current)])
        let original = try JSONEncoder().encode(archive)
        let legacy = folder.appending(path: "ledger.json")
        try original.write(to: legacy)
        let url = folder.appending(path: "ledger.sqlite")
        let store = ExpenseStore(url: url)
        var snapshot = try await store.load()

        #expect(snapshot.expenses == [expense])
        #expect(snapshot.bills == [bill])
        #expect(snapshot.billSettlements == [settlement])
        #expect(snapshot.categoryBudgetLimits[key]?[.home] == 150000)
        #expect(snapshot.budgets[key] == 200000)
        snapshot.expenses = []
        try await store.save(snapshot)
        let reopened = try await ExpenseStore(url: url).load()

        #expect(reopened.expenses.isEmpty)
        #expect(reopened.billSettlements == [settlement])
        #expect(try Data(contentsOf: legacy) == original)
    }

    @Test func sameDayCountsRegardlessOfTime() throws {
        let today = Calendar.current.startOfDay(for: .now)
        let evening = try #require(Calendar.current.date(byAdding: .hour, value: 22, to: today))
        let expense = Expense(title: "Dinner", cents: 100, date: evening, category: .food)

        #expect(!ExpenseRules.isPlanned(expense, asOf: today))
    }

    @Test func malformedLegacyFileIsRetainedAndNeverInitializedAsEmpty() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let original = Data("invalid legacy ledger".utf8)
        let legacy = folder.appending(path: "ledger.json")
        try original.write(to: legacy)
        let store = ExpenseStore(url: folder.appending(path: "ledger.sqlite"))
        await #expect(throws: (any Error).self) { try await store.load() }
        await #expect(throws: (any Error).self) { try await store.save(LedgerSnapshot()) }

        #expect(try Data(contentsOf: legacy) == original)
    }
}
