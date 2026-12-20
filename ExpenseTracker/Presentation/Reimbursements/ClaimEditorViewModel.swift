//
//  ClaimEditorViewModel.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//

import Foundation
import Observation
import UniformTypeIdentifiers

/// Owns the unsaved claim and removes uncommitted receipt copies when the editor is released.
@MainActor @Observable
final class ClaimEditorViewModel {
    var title = ""
    var payer = ""
    var amount = ""
    var date = Date.now
    var due = Date.now
    var hasDue = false
    var notes = ""
    var validation: String?
    var draftID = UUID()
    var initialized = false
    var completed = false
    var receiptFilename: String?
    private let receipts = ClaimDraftReceipts()
    private let tasks = ViewModelTaskScope()
    var loadingReceipt = false
    var hasFollowUp = false
    var followUp = Date.now.addingTimeInterval(86400)
    var reminderDenied = false
    var expenseID: UUID?
    var isSubmitting = false

    func attach(_ data: Data, type: UTType) {
        do {
            let name = try ClaimReceiptStore.save(data, type: type)
            receipts.names.append(name)
            receiptFilename = name
            validation = nil
        } catch { validation = error.localizedDescription }
    }

    func formatted(_ cents: Int) -> String {
        (Decimal(cents) / 100).formatted(.number.precision(.fractionLength(2)).grouping(.never))
    }

    func save(model: LedgerViewModel, claim: ReimbursementClaim?, onSaved: @escaping () -> Void) {
        guard !completed, !isSubmitting, !loadingReceipt, !model.isSaving else { return }
        guard let value = makeDraft(editing: claim, today: model.referenceDate) else { return }

        isSubmitting = true
        let wantsReminder = hasFollowUp
        let receiptOwner = receipts
        let committedReceipt = value.receiptFilename
        let oldReceipt = claim?.receiptFilename

        Task.scoped(
            to: tasks,
            operation: {
                let reminderGranted =
                    wantsReminder
                    ? await ClaimReminderScheduler.shared.requestAuthorization()
                    : true

                try Task<Never, Never>.checkCancellation()
                guard await model.saveClaim(value) else {
                    return (saved: false, reminderGranted: reminderGranted)
                }
                // Receipt ownership follows the durable write even if the editor disappears.
                receiptOwner.commit(committedReceipt, replacing: oldReceipt)
                return (saved: true, reminderGranted: reminderGranted)
            },
            onSuccess: { [weak self] result in
                guard let self else { return }

                self.isSubmitting = false
                guard result.saved else { return }
                self.completed = true
                guard result.reminderGranted else {
                    self.reminderDenied = true
                    return
                }
                onSaved()
            },
            onFailure: { [weak self] error in
                self?.isSubmitting = false
                self?.validation = error.localizedDescription
            })
    }

    private func makeDraft(editing claim: ReimbursementClaim?, today: Date) -> ReimbursementClaim? {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let payer = payer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            Calendar.current.startOfDay(for: date) <= today,
            let cents = ExpenseRules.cents(from: amount),
            !title.isEmpty,
            !payer.isEmpty
        else {
            validation = "Enter a description, person or organization, and a positive amount."
            return nil
        }

        var value =
            claim
            ?? ReimbursementClaim(
                id: draftID, title: title, payer: payer, cents: cents, date: date)
        value.title = title
        value.payer = payer
        value.cents = cents
        value.date = date
        value.dueDate = hasDue ? due : nil
        value.notes = notes
        value.receiptFilename = receiptFilename
        value.followUpDate = hasFollowUp ? followUp : nil
        value.expenseID = claim?.expenseID ?? expenseID
        return value
    }
}

/// Releases only receipt copies that never became part of a committed claim.
private final class ClaimDraftReceipts {
    var names: [String] = []
    private var retained: String?

    /// Keeps the committed file and removes the previous copy after the ledger save succeeds.
    func commit(_ filename: String?, replacing previous: String?) {
        retained = filename
        guard let previous, previous != filename else { return }

        ClaimReceiptStore.remove(previous)
    }

    deinit { for name in names where name != retained { ClaimReceiptStore.remove(name) } }
}
