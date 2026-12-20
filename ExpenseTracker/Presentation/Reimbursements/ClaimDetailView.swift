//
//  ClaimDetailView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//

import SwiftUI
import UIKit

struct ClaimDetailView: View {
    @Bindable var model: LedgerViewModel
    let claimID: UUID
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var previewingReceipt = false
    @State private var deleting = false
    @State private var amount = ""
    @State private var paymentDate = Date.now
    @State private var validation: String?
    @State private var removingPayment: UUID?
    private var claim: ReimbursementClaim? { model.claims.first { $0.id == claimID } }
    var body: some View {
        Group {
            if let claim {
                Form {
                    Section {
                        LabeledContent("Owed by", value: claim.payer)
                        LabeledContent("Original amount", value: model.money(claim.cents))
                        LabeledContent("Received", value: model.money(claim.repaidCents))
                        LabeledContent("Remaining", value: model.money(claim.remainingCents))
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("claimRemainingBalance")
                        LabeledContent(
                            "Paid on", value: claim.date.formatted(date: .abbreviated, time: .omitted))
                        if let due = claim.dueDate {
                            LabeledContent(
                                "Expected", value: due.formatted(date: .abbreviated, time: .omitted))
                        }
                        if let followUp = claim.followUpDate {
                            LabeledContent(
                                "Follow up", value: followUp.formatted(date: .abbreviated, time: .shortened))
                        }
                        if let requested = claim.requestedDate {
                            LabeledContent(
                                "Requested", value: requested.formatted(date: .abbreviated, time: .omitted))
                        } else if !claim.isPaid {
                            Button("Mark requested / submitted") {
                                var next = claim
                                next.requestedDate = .now
                                Task { _ = await model.saveClaim(next) }
                            }.disabled(model.isSaving).accessibilityIdentifier("markClaimRequested")
                        }
                        if !claim.notes.isEmpty { Text(claim.notes) }
                    }
                    if !claim.isPaid {
                        Section("Record money received") {
                            TextField("Amount · USD", text: $amount).accessibilityIdentifier(
                                "repaymentAmount"
                            ).keyboardType(.decimalPad)
                            DatePicker(
                                "Received on", selection: $paymentDate,
                                in: claim.date...max(claim.date, Date.now), displayedComponents: .date)
                            Button("Record repayment") {
                                guard let cents = ExpenseRules.cents(from: amount),
                                    cents <= claim.remainingCents
                                else {
                                    validation =
                                        "Enter a positive amount no greater than the remaining balance."
                                    return
                                }
                                Task {
                                    if await model.recordRepayment(
                                        claimID: claimID, cents: cents, date: paymentDate)
                                    {
                                        amount = ""
                                        validation = nil
                                    }
                                }
                            }.disabled(model.isSaving).accessibilityIdentifier("recordRepayment")
                            if let validation { Text(validation).foregroundStyle(.red) }
                        }
                    }
                    if let name = claim.receiptFilename, let url = ClaimReceiptStore.url(name) {
                        Section("Receipt") {
                            Button("View receipt", systemImage: "doc.richtext") { previewingReceipt = true }
                                .accessibilityIdentifier("viewClaimReceipt")
                            ShareLink("Share receipt", item: url)
                        }
                        .sheet(isPresented: $previewingReceipt) { ReceiptPreview(url: url) }
                    }
                    Section("Repayment history") {
                        ForEach(claim.repayments) { payment in
                            HStack {
                                Text(payment.date.formatted(date: .abbreviated, time: .omitted))
                                Spacer()
                                Text(model.money(payment.cents))
                                Button("Remove", systemImage: "trash", role: .destructive) {
                                    removingPayment = payment.id
                                }.labelStyle(.iconOnly).disabled(model.isSaving)
                            }
                        }
                    }
                    Section {
                        ShareLink(
                            item:
                                "\(claim.title)\nOwed by: \(claim.payer)\nOriginal amount: \(model.money(claim.cents))\nReceived: \(model.money(claim.repaidCents))\nRemaining: \(model.money(claim.remainingCents))\n\(claim.notes)"
                        ) { Label("Share summary", systemImage: "square.and.arrow.up") }
                        Button("Delete claim", role: .destructive) { deleting = true }.disabled(
                            model.isSaving)
                    }
                    if let error = model.error { Text(error).foregroundStyle(.red) }
                }
                .buttonStyle(.borderless)
                .navigationTitle(claim.title)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Edit") { editing = true }.disabled(model.isSaving)
                    }
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") {
                            UIApplication.shared.sendAction(
                                #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        }
                    }
                }
                .sheet(isPresented: $editing) { ClaimEditorView(model: model, claim: claim) }
                .confirmationDialog(
                    "Remove this repayment? The outstanding balance will increase.",
                    isPresented: Binding(
                        get: { removingPayment != nil }, set: { if !$0 { removingPayment = nil } }),
                    titleVisibility: .visible
                ) {
                    Button("Remove repayment", role: .destructive) {
                        if let id = removingPayment {
                            Task {
                                _ = await model.removeRepayment(claimID: claimID, repaymentID: id)
                                removingPayment = nil
                            }
                        }
                    }.accessibilityIdentifier("confirmRemoveRepayment")
                }
                .confirmationDialog(
                    "Delete this claim and its repayment history?", isPresented: $deleting,
                    titleVisibility: .visible
                ) {
                    Button("Delete claim", role: .destructive) {
                        Task { if await model.deleteClaim(claim) { dismiss() } }
                    }.accessibilityIdentifier("confirmDeleteClaim")
                }
            } else {
                ContentUnavailableView("Claim unavailable", systemImage: "doc")
            }
        }
    }
}
