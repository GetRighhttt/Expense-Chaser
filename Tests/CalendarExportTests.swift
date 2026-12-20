//
//  CalendarExportTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Testing

@testable import ExpenseCore

@MainActor
private final class TestCalendarWriter: CalendarEventWriting {
    var canWrite = false
    var grantsAccess = true
    var failsToSave = false
    var requestCount = 0
    var drafts: [ExpenseCalendarDraft] = []

    func requestAccess() async throws -> Bool {
        requestCount += 1
        canWrite = grantsAccess
        return grantsAccess
    }

    func add(_ draft: ExpenseCalendarDraft) throws {
        if failsToSave { throw CocoaError(.fileWriteUnknown) }
        drafts.append(draft)
    }
}

struct CalendarExportTests {
    @Test @MainActor func optInIsRequiredAndDenialKeepsPreferenceOff() async throws {
        let suite = UUID().uuidString
        let preferences = try #require(UserDefaults(suiteName: suite))
        defer { preferences.removePersistentDomain(forName: suite) }
        let writer = TestCalendarWriter()
        let settings = CalendarSettingsViewModel(preferences: preferences, writer: writer)
        let expense = Expense(title: "Coffee", cents: 499, date: .now, category: .food)

        #expect(!settings.isEnabled)
        #expect(settings.exportNewExpense(expense, currency: "USD") == nil)
        #expect(writer.requestCount == 0)
        #expect(writer.drafts.isEmpty)
        writer.grantsAccess = false
        await settings.setEnabled(true)

        #expect(!settings.isEnabled)
        #expect(settings.message != nil)
        #expect(writer.requestCount == 1)
    }

    @Test @MainActor func enabledExportPersistsPreferenceAndHonorsTurningOff() async throws {
        let suite = UUID().uuidString
        let preferences = try #require(UserDefaults(suiteName: suite))
        defer { preferences.removePersistentDomain(forName: suite) }
        let writer = TestCalendarWriter()
        let settings = CalendarSettingsViewModel(preferences: preferences, writer: writer)
        await settings.setEnabled(true)

        #expect(settings.isEnabled)
        let expense = Expense(title: "Coffee", cents: 499, date: .now, category: .food)

        #expect(settings.exportNewExpense(expense, currency: "USD") == nil)
        #expect(writer.drafts.count == 1)
        #expect(writer.drafts.first?.title.contains("Coffee") == true)
        #expect(writer.drafts.first?.date == expense.date)
        let reopened = CalendarSettingsViewModel(preferences: preferences, writer: writer)

        #expect(reopened.isEnabled)
        await settings.setEnabled(false)

        #expect(settings.exportNewExpense(expense, currency: "USD") == nil)
        #expect(writer.drafts.count == 1)
        writer.canWrite = false
        reopened.refreshAuthorization()

        #expect(!reopened.isEnabled)
    }

    @Test @MainActor func editsUndoAndFailedExportsDoNotDuplicateOrLoseExpenses() async throws {
        let suite = UUID().uuidString
        let preferences = try #require(UserDefaults(suiteName: suite))
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer {
            preferences.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: folder)
        }
        let writer = TestCalendarWriter()
        let settings = CalendarSettingsViewModel(preferences: preferences, writer: writer)
        await settings.setEnabled(true)
        let ledger = LedgerViewModel(
            store: ExpenseStore(url: folder.appending(path: "ledger.sqlite")), calendarExport: settings)
        await ledger.load()
        var expense = Expense(
            title: "Coffee", cents: 499, date: Calendar.current.startOfDay(for: .now), category: .food)
        #expect(await ledger.save(expense))
        expense.cents = 599
        #expect(await ledger.save(expense))
        await ledger.delete(expense)
        await ledger.undoDelete()

        #expect(writer.drafts.count == 1)
        writer.failsToSave = true
        let another = Expense(
            title: "Groceries", cents: 2500, date: Calendar.current.startOfDay(for: .now), category: .food)
        #expect(await ledger.save(another))
        #expect(ledger.expenses.contains(another))
        #expect(ledger.calendarNotice != nil)
        let reopened = try await ExpenseStore(url: folder.appending(path: "ledger.sqlite")).load()

        #expect(reopened.expenses.contains(another))
    }
}
