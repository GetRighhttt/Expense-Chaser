//
//  ExpenseEditorView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct ExpenseEditorView: View {
    let model: LedgerViewModel
    var expense: Expense?
    let onSaved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var dateTimeZone = TimeZone.current
    @State private var title = ""
    @State private var amount = ""
    @State private var date = Date.now
    @State private var category = ExpenseCategory.food
    @State private var place: ExpensePlace?
    @State private var choosingPlace = false
    @State private var scanningReceipt = false
    @State private var validation: String?
    @State private var feedback = TransactionFeedback()
    @FocusState private var amountFocused: Bool
    @FocusState private var titleFocused: Bool
    @State private var initialized = false
    @State private var draftID = UUID()
    @State private var completed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack {
                        Text(
                            expense == nil ? "A LITTLE SPENT. A LITTLE CLEARER." : "KEEP YOUR LEDGER IN STEP."
                        )
                        .font(.caption2.weight(.semibold)).tracking(1.5)
                        Spacer()
                        PennyView(size: 35)
                    }.foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Amount · USD").font(.subheadline).foregroundStyle(.secondary)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("$").foregroundStyle(LedgerTheme.copper)
                            TextField("0.00", text: $amount).keyboardType(.decimalPad).focused($amountFocused)
                                .accessibilityLabel("Amount in US dollars").accessibilityIdentifier(
                                    "expenseAmount")
                        }.font(.system(.largeTitle, design: .serif, weight: .medium))
                        Rectangle().fill(LedgerTheme.copper.opacity(0.4)).frame(height: 1)
                    }
                    Button {
                        amountFocused = false
                        titleFocused = false
                        scanningReceipt = true
                    } label: {
                        Label("Scan receipt", systemImage: "camera")
                            .font(.subheadline.weight(.medium))
                    }.disabled(model.isSaving).accessibilityIdentifier("scanReceipt")
                    TextField("What was it for?", text: $title).accessibilityIdentifier("expenseTitle")
                        .focused($titleFocused).submitLabel(.done).onSubmit { titleFocused = false }.font(
                            .title3
                        ).textInputAutocapitalization(
                            .sentences
                        ).padding(.vertical, 10)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("CATEGORY").font(.caption2.weight(.bold)).tracking(2).foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], spacing: 10) {
                            ForEach(ExpenseCategory.allCases) { item in
                                Button {
                                    category = item
                                } label: {
                                    VStack(spacing: 8) {
                                        Image(systemName: item.symbol).font(.title3)
                                        Text(item.title).font(.caption.weight(.medium))
                                    }
                                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                                    .foregroundStyle(
                                        category == item ? LedgerTheme.cream : LedgerTheme.accent
                                    )
                                    .background(
                                        category == item
                                            ? LedgerTheme.accent : LedgerTheme.accent.opacity(0.06),
                                        in: RoundedRectangle(cornerRadius: 18))
                                }.buttonStyle(.plain).accessibilityAddTraits(
                                    category == item ? [.isSelected] : [])
                            }
                        }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date).accessibilityIdentifier(
                        "expenseDate")
                    if model.isFutureDate(date) {
                        Label("Planned expense", systemImage: "calendar.badge.clock").font(
                            .subheadline.weight(.semibold)
                        ).foregroundStyle(LedgerTheme.copper)
                        Text("This amount enters your spending totals automatically on the selected date.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Button {
                        amountFocused = false
                        choosingPlace = true
                    } label: {
                        HStack {
                            Image(systemName: "mappin.and.ellipse")
                            Text(place?.name ?? "Add a place")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.font(.subheadline).padding(.vertical, 12)
                    }
                    if place != nil {
                        Button("Remove place", role: .destructive) { place = nil }.font(.caption)
                    }
                    if let validation {
                        Text(validation).font(.footnote).foregroundStyle(.red).accessibilityLabel(validation)
                    }
                    if let error = model.error { Text(error).font(.footnote).foregroundStyle(.red) }
                    LedgerPrimaryButton(
                        title: model.isSaving
                            ? "Cashing…" : model.isFutureDate(date) ? "Save plan" : "Save expense",
                        symbol: "checkmark"
                    ) { save() }.disabled(model.isSaving)
                }.padding(24)
            }.scrollDismissesKeyboard(.interactively).background(LedgerTheme.cream)
                .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                    let current = TimeZone.current
                    date = LedgerDate.rebased(date, from: dateTimeZone, to: current)
                    dateTimeZone = current
                }
                .navigationTitle(expense == nil ? "New expense" : "Edit expense")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") {
                            amountFocused = false
                            titleFocused = false
                        }
                    }
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.disabled(model.isSaving)
                    }
                }
                .interactiveDismissDisabled(model.isSaving)
                .sheet(isPresented: $choosingPlace) {
                    PlaceSearchView {
                        place = $0
                        choosingPlace = false
                    }
                }
                .sheet(isPresented: $scanningReceipt) {
                    ReceiptScanView { cents in
                        amount = (Decimal(cents) / 100).formatted(
                            .number.precision(.fractionLength(2)).grouping(.never))
                        validation = nil
                        scanningReceipt = false
                    }
                }
                .onAppear {
                    guard !initialized else { return }
                    initialized = true
                    if let expense {
                        title = expense.title
                        amount = (Decimal(expense.cents) / 100).formatted(
                            .number.precision(.fractionLength(2)).grouping(.never))
                        date = expense.date
                        category = expense.category
                        place = expense.place
                    }
                }
        }
    }

    private func save() {
        guard !completed, !model.isSaving else { return }
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            validation = "Give this expense a name."
            return
        }
        guard let cents = ExpenseRules.cents(from: amount) else {
            validation = "Enter a positive amount with up to two decimal places."
            return
        }
        validation = nil
        let record = Expense(
            id: expense?.id ?? draftID, title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            cents: cents, date: Calendar.current.startOfDay(for: date), category: category, place: place)
        Task {
            if await model.save(record), !completed {
                completed = true
                if expense != nil { feedback.saved(sound: false) }
                onSaved()
            }
        }
    }
}
