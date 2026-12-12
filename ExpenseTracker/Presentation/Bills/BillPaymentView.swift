//
//  BillPaymentView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct BillPaymentView: View {
    let feature: BillsViewModel
    let bill: RecurringBill
    let onSaved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var dateTimeZone = TimeZone.current
    @State private var amount = ""
    @State private var paymentDate = Date.now
    @State private var initialized = false
    @State private var completed = false
    @FocusState private var amountFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label(bill.title, systemImage: bill.category.symbol).font(.headline)
                    LabeledContent(
                        "Scheduled for", value: bill.nextDueDate.formatted(date: .abbreviated, time: .omitted)
                    )
                    LabeledContent("Estimate", value: feature.money(bill.cents))
                }
                Section {
                    TextField("Paid amount in USD", text: $amount).keyboardType(.decimalPad)
                        .focused($amountFocused).accessibilityIdentifier("billPaymentAmount")
                    DatePicker(
                        "Paid on", selection: $paymentDate, in: ...Date.now, displayedComponents: .date)
                } header: {
                    Text("Actual payment")
                } footer: {
                    Text(
                        "Use what you actually paid, even if the amount or date differs from the estimate. Only this payment enters your spending reports."
                    )
                }
                Section {
                    Button(feature.isSaving ? "Cashing…" : "Confirm payment", systemImage: "checkmark.seal") {
                        guard !completed else { return }
                        amountFocused = false
                        Task {
                            if await feature.markPaid(bill, amount: amount, date: paymentDate), !completed {
                                completed = true
                                onSaved()
                            }
                        }
                    }.disabled(feature.isSaving)
                    if let error = feature.formError ?? feature.actionError {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                } footer: {
                    Text(
                        "This settles one occurrence and advances its schedule. Deleting the expense later does not reopen the bill. Apple Calendar export follows your Settings preference."
                    )
                }
            }.onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                let current = TimeZone.current
                paymentDate = LedgerDate.rebased(paymentDate, from: dateTimeZone, to: current)
                dateTimeZone = current
            }
            .navigationTitle("Mark paid").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(feature.isSaving)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { amountFocused = false }
                }
            }
            .interactiveDismissDisabled(feature.isSaving)
            .onAppear {
                guard !initialized else { return }
                initialized = true
                amount = feature.editableAmount(bill.cents)
            }
        }
    }
}
