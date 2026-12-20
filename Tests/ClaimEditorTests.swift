//
//  ClaimEditorTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//

import Foundation
import Testing
@testable import ExpenseCore

@MainActor
struct ClaimEditorTests {
    private func waitForSubmission(_ editor: ClaimEditorViewModel) async {
        for _ in 0..<10000 {
            if !editor.isSubmitting { return }
            await Task.yield()
        }
        Issue.record("Editor submission did not finish")
    }

    @Test func invalidDraftDoesNotStartWrite() async {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let model = LedgerViewModel(store: ExpenseStore(url: folder.appending(path: "ledger.sqlite")))
        await model.load()
        let editor = ClaimEditorViewModel()
        var callbacks = 0
        editor.save(model: model, claim: nil) { callbacks += 1 }

        #expect(!editor.isSubmitting)
        #expect(!editor.completed)
        #expect(editor.validation != nil)
        #expect(model.claims.isEmpty)
        #expect(callbacks == 0)
    }

    @Test func doubleSaveCommitsExactlyOneClaimAndCompletes() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "ledger.sqlite")
        let model = LedgerViewModel(store: ExpenseStore(url: url))
        await model.load()
        let editor = ClaimEditorViewModel()
        editor.title = " Hotel "
        editor.payer = " Acme "
        editor.amount = editor.formatted(12000)
        editor.date = model.referenceDate
        var callbacks = 0
        editor.save(model: model, claim: nil) { callbacks += 1 }

        #expect(editor.isSubmitting)
        editor.save(model: model, claim: nil) { callbacks += 1 }
        await waitForSubmission(editor)

        #expect(editor.completed)
        #expect(callbacks == 1)
        #expect(model.claims.count == 1)
        #expect(model.claims.first?.title == "Hotel")
        #expect(model.claims.first?.payer == "Acme")
        #expect(model.claims.first?.id == editor.draftID)
        let snapshot = try await ExpenseStore(url: url).load()

        #expect(snapshot.claims == model.claims)
        editor.save(model: model, claim: nil) { callbacks += 1 }

        #expect(callbacks == 1)
    }

    @Test func failedWriteKeepsDraftEditable() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "ledger.sqlite")
        try await ExpenseStore(url: url).save(LedgerSnapshot())
        let model = LedgerViewModel(store: ExpenseStore(url: url, readOnly: true))
        await model.load()
        let editor = ClaimEditorViewModel()
        editor.title = "Hotel"
        editor.payer = "Acme"
        editor.amount = editor.formatted(12000)
        editor.date = model.referenceDate
        var callbacks = 0
        editor.save(model: model, claim: nil) { callbacks += 1 }
        await waitForSubmission(editor)

        #expect(!editor.completed)
        #expect(!editor.isSubmitting)
        #expect(model.error != nil)
        #expect(model.claims.isEmpty)
        #expect(callbacks == 0)
        editor.title = "Corrected hotel"
        #expect(editor.title == "Corrected hotel")
        #expect(editor.amount == editor.formatted(12000))
    }
}
