//
//  ClaimsView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//

import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct ClaimsView: View {
    @Bindable var model: LedgerViewModel
    let mode: ClaimsViewModel.Mode
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var query = ""
    @State private var adding = false
    @State private var selectedTool: SpendingTool?
    private var presentation: ClaimsViewModel {
        ClaimsViewModel(claims: model.claims, today: model.referenceDate)
    }
    private var claims: [ReimbursementClaim] { presentation.visible(mode: mode, query: query) }
    var body: some View {
        List {
            if mode == .outstanding && query.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        ledgerHeader
                        balance
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            if claims.isEmpty && (mode != .outstanding || !query.isEmpty) {
                ContentUnavailableView(
                    !query.isEmpty
                        ? "No matching claims"
                        : mode == .history ? "No repayments yet" : "Nothing outstanding",
                    systemImage: query.isEmpty ? "checkmark.circle" : "magnifyingglass")
            }
            if mode == .people {
                ForEach(Array(Set(claims.map(\.payer))).sorted(), id: \.self) { payer in
                    Section(
                        "\(payer) · \(model.money(claims.filter { $0.payer == payer }.reduce(0) { $0 + $1.remainingCents })) outstanding"
                    ) { ForEach(claims.filter { $0.payer == payer }) { row($0) } }
                }
            } else {
                if !claims.isEmpty {
                    Section(mode == .history ? "Money received" : "Open claims") {
                        ForEach(claims) { row($0) }
                    }
                }
            }
            if mode == .outstanding && query.isEmpty {
                Section {
                    SpendingShortcuts { selectedTool = $0 }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text("Spending tools")
                }
            }
            if let error = model.error { Text(error).foregroundStyle(.red) }
        }
        .listSectionSpacing(22)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 840)
        .frame(maxWidth: .infinity)
        .background(LedgerTheme.cream)
        .navigationTitle(mode == .outstanding ? "Outstanding" : mode == .people ? "People" : "History")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(ClaimSearch(query: $query, enabled: !emptyHome))
        .toolbar {
            if !emptyHome {
                Button("Add claim", systemImage: "plus") { adding = true }
                    .accessibilityIdentifier("addClaim")
            }
        }
        .sheet(item: $selectedTool) { tool in
            if tool == .budgets {
                BudgetOverviewView(model: model)
            } else {
                NavigationStack {
                    SpendingToolsView(model: model, close: { selectedTool = nil }, selected: tool)
                }
            }
        }
        .sheet(isPresented: $adding) { ClaimEditorView(model: model) }
    }
    private var emptyHome: Bool {
        mode == .outstanding && presentation.outstandingCents == 0 && query.isEmpty
    }

    private var ledgerHeader: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("YOUR LEDGER").font(.caption2.bold()).tracking(3).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        Text(model.referenceDate.formatted(.dateTime.month(.abbreviated).day()))
                    } else {
                        ViewThatFits(in: .horizontal) {
                            Text(model.referenceDate.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                                .fixedSize()
                            Text(
                                model.referenceDate.formatted(
                                    .dateTime.weekday(.wide).month(.abbreviated).day())
                            )
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(LedgerTheme.accent)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ledgerDate")
            Spacer(minLength: 0)
            if dynamicTypeSize <= .large {
                Image(ExpenseHeaderScene.scene(for: model.referenceDate).rawValue)
                    .resizable().scaledToFill()
                    .frame(width: 96, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .accessibilityHidden(true)
            }
        }
        // The grouped list clips the top corners even with a clear row background.
        .padding(.horizontal, 12)
        .padding(.top, 14)
    }

    private var balance: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(emptyHome ? "Nothing outstanding" : "Owed to you").font(.subheadline.weight(.medium))
                    Text(model.money(presentation.outstandingCents))
                        .font(.system(.largeTitle, design: .serif, weight: .semibold))
                        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                }
                Spacer(minLength: 4)
                if !dynamicTypeSize.isAccessibilitySize {
                    PennyView(size: 56).rotationEffect(.degrees(-14)).accessibilityHidden(true)
                }
            }
            Text(presentation.ledgerMessage(money: model.money, compact: dynamicTypeSize.isAccessibilitySize))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            if emptyHome {
                Button {
                    adding = true
                } label: {
                    Label("Add a claim", systemImage: "plus")
                        .font(.headline)
                        .foregroundStyle(LedgerTheme.forest)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Color.white, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("addClaim")
            }
        }
        .foregroundStyle(.white).padding(20)
        .background(LedgerTheme.forest.gradient, in: RoundedRectangle(cornerRadius: 24))
    }

    private func row(_ claim: ReimbursementClaim) -> some View {
        NavigationLink {
            ClaimDetailView(model: model, claimID: claim.id)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                if dynamicTypeSize.isAccessibilitySize {
                    Text(claim.title).font(.headline)
                    rowAmount(claim)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(claim.title).font(.headline)
                        Spacer(minLength: 0)
                        rowAmount(claim).layoutPriority(1)
                    }
                }
                Text(claim.payer).foregroundStyle(.secondary)
                if let due = claim.dueDate, !claim.isPaid {
                    Text("Expected \(due.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption).foregroundStyle(
                            due < Calendar.current.startOfDay(for: .now) ? .red : .secondary)
                }
                Text(presentation.status(claim)).font(.caption)
            }.padding(.vertical, 5)
        }
    }
    private func rowAmount(_ claim: ReimbursementClaim) -> some View {
        Text(model.money(mode == .history ? claim.repaidCents : claim.remainingCents))
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
    }
}

private struct ClaimSearch: ViewModifier {
    @Binding var query: String
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.searchable(text: $query, prompt: "Find a person or claim")
        } else {
            content
        }
    }
}

struct ClaimEditorView: View {
    let model: LedgerViewModel
    var claim: ReimbursementClaim?
    @Environment(\.dismiss) private var dismiss
    @State private var editor = ClaimEditorViewModel()
    @State private var scanning = false
    @State private var photo: PhotosPickerItem?
    @State private var importingReceipt = false
    @State private var selectingExpense = false
    @State private var expenseQuery = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("Money you covered") {
                    TextField("What was it for?", text: $editor.title).accessibilityIdentifier("claimTitle")
                    TextField("Who owes you?", text: $editor.payer).accessibilityIdentifier("claimPayer")
                    TextField("Amount owed · USD", text: $editor.amount).accessibilityIdentifier(
                        "claimAmount"
                    )
                    .keyboardType(.decimalPad)
                    Button("Scan receipt amount", systemImage: "camera") { scanning = true }
                    DatePicker(
                        "Paid on", selection: $editor.date, in: ...Date.now, displayedComponents: .date)
                }
                Section {
                    Toggle("Expected repayment date", isOn: $editor.hasDue)
                    if editor.hasDue {
                        DatePicker("Expected", selection: $editor.due, displayedComponents: .date)
                    }
                    TextField("Notes", text: $editor.notes, axis: .vertical)
                }
                Section("Follow up") {
                    Toggle("Remind me to follow up", isOn: $editor.hasFollowUp)
                    if editor.hasFollowUp {
                        DatePicker(
                            "Remind me", selection: $editor.followUp, in: min(editor.followUp, .now)...)
                    }

                }
                Section("Supporting receipt · optional") {
                    if editor.receiptFilename != nil {
                        Text("Receipt attached").font(.caption)
                        Button("Remove attachment", role: .destructive) { editor.receiptFilename = nil }
                    }
                    PhotosPicker("Attach receipt photo", selection: $photo, matching: .images)
                    Button("Attach image or PDF") { importingReceipt = true }
                    Text("Attachments stay on this device. Scanning an amount does not attach its photo.")
                        .font(.caption)
                    if editor.loadingReceipt { ProgressView("Importing receipt…") }
                }.disabled(editor.loadingReceipt || model.isSaving)
                if claim == nil, !model.expenses.isEmpty {
                    Section {
                        Button("Use an existing expense") { selectingExpense = true }
                    }
                }
                if let validation = editor.validation { Text(validation).foregroundStyle(.red) }
                if let error = model.error { Text(error).foregroundStyle(.red) }
            }
            .disabled(editor.isSubmitting || editor.loadingReceipt || editor.completed)
            .navigationTitle(claim == nil ? "New claim" : "Edit claim")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        UIApplication.shared.sendAction(
                            #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(
                        model.isSaving || editor.isSubmitting || editor.loadingReceipt)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(
                        model.isSaving || editor.isSubmitting || editor.completed || editor.loadingReceipt
                    )
                    .accessibilityIdentifier(
                        "saveClaim")
                }
            }
            .interactiveDismissDisabled(model.isSaving || editor.isSubmitting || editor.loadingReceipt)
            .sheet(isPresented: $scanning) {
                ReceiptScanView { cents in
                    editor.amount = editor.formatted(cents)
                    scanning = false
                }
            }
            .sheet(isPresented: $selectingExpense) {
                NavigationStack {
                    List(
                        model.expenses.filter { expense in
                            (expenseQuery.isEmpty
                                || expense.title.localizedCaseInsensitiveContains(expenseQuery))
                                && !model.isPlanned(expense)
                                && !model.claims.contains(where: { $0.expenseID == expense.id })
                        }
                    ) { expense in
                        Button(expense.title) {
                            editor.title = expense.title
                            editor.amount = editor.formatted(expense.cents)
                            editor.date = expense.date
                            editor.expenseID = expense.id
                            selectingExpense = false
                        }
                    }.searchable(text: $expenseQuery).navigationTitle("Choose expense")
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancel") { selectingExpense = false }
                            }
                        }
                }
            }
            .fileImporter(isPresented: $importingReceipt, allowedContentTypes: [.image, .pdf]) { result in
                do {
                    let url = try result.get()
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                    guard size <= ClaimReceiptStore.maximumBytes else {
                        throw ClaimReceiptStore.ReceiptError.size
                    }
                    editor.attach(
                        try Data(contentsOf: url), type: UTType(filenameExtension: url.pathExtension) ?? .data
                    )
                } catch { editor.validation = error.localizedDescription }
            }
            .task(id: photo) {
                guard let photo else { return }
                editor.loadingReceipt = true
                defer {
                    editor.loadingReceipt = false
                    self.photo = nil
                }
                do {
                    guard let data = try await photo.loadTransferable(type: Data.self), !Task.isCancelled
                    else { return }
                    editor.attach(data, type: photo.supportedContentTypes.first ?? .image)
                } catch { editor.validation = error.localizedDescription }
            }
            .alert("Claim saved; notifications disabled", isPresented: $editor.reminderDenied) {
                Button("Done") { dismiss() }
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                    dismiss()
                }
            } message: {
                Text("Enable notifications in Settings to receive follow-up reminders.")
            }
            .onAppear {
                guard !editor.initialized else { return }
                editor.initialized = true
                if let claim {
                    editor.receiptFilename = claim.receiptFilename
                    editor.hasFollowUp = claim.followUpDate != nil
                    editor.followUp = claim.followUpDate ?? .now.addingTimeInterval(86400)
                    editor.title = claim.title
                    editor.payer = claim.payer
                    editor.amount = editor.formatted(claim.cents)
                    editor.date = claim.date
                    editor.hasDue = claim.dueDate != nil
                    editor.due = claim.dueDate ?? .now
                    editor.notes = claim.notes
                }
            }
        }
    }
    private func save() { editor.save(model: model, claim: claim) { dismiss() } }
}

/// The same destinations are available from Outstanding and Settings.
enum SpendingTool: String, CaseIterable, Identifiable {
    case purchases, budgets, bills, calendar, insights, places
    var id: Self { self }
    var settingsTitle: String {
        switch self {
        case .calendar: "Spending calendar"
        case .insights: "Spending insights"
        case .places: "Merchant places"
        case .bills: "Recurring bills"
        default: rawValue.capitalized
        }
    }
    var symbol: String {
        switch self {
        case .purchases: "basket.fill"
        case .budgets: "chart.pie.fill"
        case .bills: "doc.text.fill"
        case .calendar: "calendar"
        case .insights: "chart.bar.fill"
        case .places: "map.fill"
        }
    }
}

private struct SpendingShortcuts: View {
    let open: (SpendingTool) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var width
    private var columns: [GridItem] {
        let count = typeSize.isAccessibilitySize ? 1 : typeSize > .large ? 2 : width == .regular ? 6 : 3
        return Array(repeating: GridItem(.flexible(), spacing: 8), count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(SpendingTool.allCases) { tool in
                Button {
                    open(tool)
                } label: {
                    VStack(spacing: 7) {
                        Image(systemName: tool.symbol).font(.title3)
                            .foregroundStyle(LedgerTheme.copper).accessibilityHidden(true)
                        Text(tool.rawValue.capitalized).font(.subheadline.weight(.medium))
                            .multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity, minHeight: 66).padding(.vertical, 9)
                        .background(
                            LedgerTheme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                }.buttonStyle(.plain).accessibilityIdentifier("homeTool-" + tool.rawValue)
            }
        }
    }
}
