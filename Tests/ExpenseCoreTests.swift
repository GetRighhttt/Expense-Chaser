//
//  ExpenseCoreTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Testing

@testable import ExpenseCore

struct ExpenseCoreTests {
    @Test func decimalInputIsExactAndLocaleAware() {
        #expect(ExpenseRules.cents(from: "4.99", locale: Locale(identifier: "en_US")) == 499)
        #expect(ExpenseRules.cents(from: "4,99", locale: Locale(identifier: "de_DE")) == 499)
        #expect(ExpenseRules.cents(from: "10", locale: Locale(identifier: "en_US")) == 1000)
        for invalid in ["0", "-1", "NaN", "1.234", "1x", "", "1,000", "9999999999"] {
            #expect(ExpenseRules.cents(from: invalid, locale: Locale(identifier: "en_US")) == nil)
        }
    }

    @Test func nextMonthBoundaryIsExcluded() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 1)))
        let end = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        let items = [
            Expense(title: "December", cents: 100, date: start, category: .food),
            Expense(title: "January", cents: 200, date: end, category: .home),
        ]
        #expect(
            ExpenseRules.inMonth(items, month: start, calendar: calendar).map(\.title) == ["December"])
    }

    @Test @MainActor func ledgerPersistsEditsAndUndoWithoutDuplicates() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ExpenseStore(url: folder.appending(path: "ledger.sqlite"))
        let model = LedgerViewModel(store: store)
        await model.load()

        #expect(model.expenses.isEmpty)
        var item = Expense(
            title: "Coffee", cents: 499, date: Calendar.current.startOfDay(for: .now), category: .food)
        #expect(await model.save(item))
        item.cents = 599
        #expect(await model.save(item))
        #expect(model.expenses.count == 1)
        await model.delete(item)

        #expect(model.expenses.isEmpty)
        await model.undoDelete()
        await model.undoDelete()

        #expect(model.expenses == [item])
        #expect(await model.setBudget(50_000))
        let reopened = LedgerViewModel(store: store)
        await reopened.load()

        #expect(reopened.expenses == [item])
        #expect(reopened.budget == 50_000)
        #expect(reopened.total == 599)
    }

    @Test @MainActor func corruptStorageCannotBeOverwrittenByNormalSave() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "ledger.sqlite")
        let original = Data("broken data".utf8)
        try original.write(to: url)
        let model = LedgerViewModel(store: ExpenseStore(url: url))
        await model.load()

        #expect(model.phase == .failed)
        #expect(
            await model.save(
                Expense(
                    title: "Coffee", cents: 100, date: Calendar.current.startOfDay(for: .now), category: .food
                )) == false)
        #expect(try Data(contentsOf: url) == original)
    }

    @Test @MainActor func failedWriteDoesNotPublishUnsavedExpense() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "ledger.sqlite")
        _ = try await ExpenseStore(url: url).load()
        let model = LedgerViewModel(store: ExpenseStore(url: url, readOnly: true))
        await model.load()

        #expect(model.phase == .ready)
        #expect(
            await model.save(
                Expense(
                    title: "Coffee", cents: 100, date: Calendar.current.startOfDay(for: .now), category: .food
                )) == false)
        #expect(model.expenses.isEmpty)
        #expect(model.error != nil)
        #expect(!model.isSaving)
    }
}
