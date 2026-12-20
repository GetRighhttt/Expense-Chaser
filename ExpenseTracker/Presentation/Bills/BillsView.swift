//
//  BillsView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct BillsView: View {
    @State private var feature: BillsViewModel
    let onExpenseSaved: () -> Void
    @State private var addingBill = false
    @State private var payment: RecurringBill?
    @State private var skipConfirmation: RecurringBill?
    @State private var paidConfirmation = false
    @State private var showingCalendarNotice = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    init(model: LedgerViewModel, onExpenseSaved: @escaping () -> Void = {}) {
        _feature = State(initialValue: BillsViewModel(ledger: model))
        self.onExpenseSaved = onExpenseSaved
    }

    var body: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 15) {
                    Image(systemName: "calendar.badge.clock").font(.title2).foregroundStyle(
                        LedgerTheme.copper
                    )
                    .frame(width: 48, height: 48).background(
                        LedgerTheme.copper.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("A little less to remember.").font(.title3.weight(.medium)).fontDesign(.serif)
                        Text("Bills are plans. Spending starts when you mark one paid.").font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }.padding(.vertical, 12)
            }.listRowBackground(Color.clear).listRowSeparator(.hidden)
            if feature.activeRows.isEmpty && feature.pausedRows.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("Room for a routine", systemImage: "repeat")
                    } description: {
                        Text("Keep rent, subscriptions and regular bills in one place.")
                    } actions: {
                        Button("Add a recurring bill") {
                            feature.formError = nil
                            addingBill = true
                        }.buttonStyle(.borderedProminent)
                    }
                }.listRowBackground(Color.clear)
            }
            if !feature.activeRows.isEmpty {
                Section("Upcoming & overdue") {
                    ForEach(feature.activeRows) { row in activeRow(row) }
                }.listRowBackground(Color.clear)
            }
            if !feature.pausedRows.isEmpty {
                Section("Paused") {
                    ForEach(feature.pausedRows) { row in
                        VStack(alignment: .leading, spacing: 12) {
                            billSummary(row)
                            Button("Resume schedule", systemImage: "play") {
                                Task { await feature.pause(row.bill, paused: false) }
                            }
                            .font(.subheadline).disabled(feature.isSaving)
                        }.padding(.vertical, 10)
                    }
                }.listRowBackground(Color.clear)
            }
            if !feature.recentHistory.isEmpty {
                Section {
                    ForEach(feature.recentHistory) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: item.isPaid ? "checkmark.circle" : "arrow.forward.circle")
                                .foregroundStyle(item.isPaid ? LedgerTheme.accent : .secondary)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title).font(.subheadline.weight(.medium))
                                Text("Due \(item.dueDate)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(item.status).font(.caption.weight(.semibold))
                        }.padding(.vertical, 5).accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Recent occurrences")
                } footer: {
                    Text(
                        "Deleting a payment expense does not reopen its bill. Pause a schedule to stop tracking future occurrences."
                    )
                }.listRowBackground(Color.clear)
            }
            if let error = feature.actionError {
                Section { Text(error).font(.footnote).foregroundStyle(.red) }.listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain).scrollContentBackground(.hidden).background(LedgerTheme.cream)
        .navigationTitle("Recurring bills").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    feature.formError = nil
                    addingBill = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add recurring bill")
            }
        }
        .sheet(isPresented: $addingBill) { BillEditorView(feature: feature) { addingBill = false } }
        .sheet(item: $payment, onDismiss: { showingCalendarNotice = feature.calendarNotice != nil }) { bill in
            BillPaymentView(feature: feature, bill: bill) {
                payment = nil
                withAnimation(reduceMotion ? nil : .billConfirmation) { paidConfirmation = true }
                onExpenseSaved()
            }
        }
        .alert("Apple Calendar", isPresented: $showingCalendarNotice) {
            Button("OK") { feature.clearCalendarNotice() }
        } message: {
            Text(feature.calendarNotice ?? "")
        }
        .confirmationDialog(
            "Skip this occurrence?",
            isPresented: Binding(
                get: { skipConfirmation != nil }, set: { if !$0 { skipConfirmation = nil } }),
            titleVisibility: .visible
        ) {
            if let bill = skipConfirmation {
                Button("Skip \(bill.nextDueDate.formatted(date: .abbreviated, time: .omitted))") {
                    skipConfirmation = nil
                    Task { await feature.skip(bill) }
                }
            }
            Button("Cancel", role: .cancel) { skipConfirmation = nil }
        } message: {
            Text("The bill advances to its next due date without adding an expense.")
        }
        .overlay(alignment: .top) {
            if paidConfirmation {
                Label("Paid", systemImage: "checkmark.seal.fill").font(.title3.weight(.bold))
                    .foregroundStyle(LedgerTheme.accent).padding(.horizontal, 24).padding(.vertical, 16)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(LedgerTheme.accent.opacity(0.3)))
                    .padding(.top, 12).transition(reduceMotion ? .opacity : .billPaidStamp).allowsHitTesting(
                        false
                    )
                    .accessibilityLabel("Bill marked paid")
            }
        }
        .task(id: paidConfirmation) {
            guard paidConfirmation else { return }
            try? await Task.sleep(for: .milliseconds(1100))
            guard !Task.isCancelled else { return }

            withAnimation(reduceMotion ? nil : .billConfirmation) { paidConfirmation = false }
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { paidConfirmation = false } }
    }

    private func activeRow(_ row: BillRowPresentation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            billSummary(row)
            HStack {
                Button("Mark paid", systemImage: "checkmark") {
                    feature.formError = nil
                    payment = row.bill
                }
                .font(.subheadline.weight(.semibold)).buttonStyle(.bordered).disabled(feature.isSaving)
                Spacer()
                Menu {
                    Button("Skip this occurrence", systemImage: "arrow.forward") {
                        skipConfirmation = row.bill
                    }
                    Button("Pause schedule", systemImage: "pause") {
                        Task { await feature.pause(row.bill, paused: true) }
                    }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Options for \(row.bill.title)").disabled(feature.isSaving)
            }
        }.padding(.vertical, 10)
    }

    private func billSummary(_ row: BillRowPresentation) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Label(row.bill.title, systemImage: row.bill.category.symbol).font(.headline)
                    Spacer()
                    Text(row.amount).font(.headline).monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 6) {
                    Label(row.bill.title, systemImage: row.bill.category.symbol).font(.headline)
                    Text(row.amount).font(.headline).monospacedDigit()
                }
            }
            Text("\(row.frequency) · \(row.dueDate)").font(.subheadline).foregroundStyle(.secondary)
            Label(
                row.statusLabel,
                systemImage: row.status == .overdue
                    ? "exclamationmark.circle" : row.status == .paused ? "pause.circle" : "clock"
            )
            .font(.caption.weight(.semibold)).foregroundStyle(
                row.status == .overdue ? LedgerTheme.copper : LedgerTheme.accent)
        }
    }
}
