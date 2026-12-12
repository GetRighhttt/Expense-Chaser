//
//  BillEditorView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct BillEditorView: View {
    let feature: BillsViewModel
    let onSaved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var dateTimeZone = TimeZone.current
    @State private var id = UUID()
    @State private var title = ""
    @State private var amount = ""
    @State private var dueDate = Date.now
    @State private var frequency = BillFrequency.monthly
    @State private var category = ExpenseCategory.home
    @State private var completed = false
    @FocusState private var focusedField: Field?
    private enum Field { case title, amount }

    var body: some View {
        NavigationStack {
            Form {
                Section("Bill details") {
                    TextField("Name, such as Internet", text: $title).textInputAutocapitalization(.words)
                        .focused($focusedField, equals: .title).submitLabel(.next)
                        .onSubmit { focusedField = .amount }.accessibilityIdentifier("billTitle")
                    TextField("Estimated amount in USD", text: $amount).keyboardType(.decimalPad)
                        .focused($focusedField, equals: .amount).accessibilityIdentifier("billAmount")
                    Picker("Category", selection: $category) {
                        ForEach(ExpenseCategory.allCases) { category in
                            Label(category.title, systemImage: category.symbol).tag(category)
                        }
                    }
                }
                Section {
                    Picker("Repeats", selection: $frequency) {
                        ForEach(BillFrequency.allCases) { frequency in Text(frequency.title).tag(frequency) }
                    }
                    DatePicker("First due", selection: $dueDate, displayedComponents: .date)
                } header: {
                    Text("Schedule")
                } footer: {
                    Text(scheduleExplanation)
                }
                Section {
                    Button(feature.isSaving ? "Saving…" : "Create bill", systemImage: "calendar.badge.plus") {
                        guard !completed else { return }
                        focusedField = nil
                        Task {
                            if await feature.saveBill(
                                id: id, title: title, amount: amount, category: category,
                                frequency: frequency, dueDate: dueDate), !completed
                            {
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
                        "Creating a schedule doesn’t record spending or add an Apple Calendar event. Confirm a payment when it happens."
                    )
                }
            }.onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                let current = TimeZone.current
                dueDate = LedgerDate.rebased(dueDate, from: dateTimeZone, to: current)
                dateTimeZone = current
            }
            .navigationTitle("New recurring bill").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(feature.isSaving)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focusedField = nil }
                }
            }
            .interactiveDismissDisabled(feature.isSaving)
        }
    }

    private var scheduleExplanation: String {
        switch frequency {
        case .weekly: "The next occurrence is due seven calendar days later."
        case .monthly:
            "The selected day stays your anchor. Bills due on the 29th–31st use the last day in a shorter month, then return to their original day."
        case .yearly:
            "The selected month and day stay your anchor. February 29 uses February 28 in years without a leap day."
        }
    }
}
