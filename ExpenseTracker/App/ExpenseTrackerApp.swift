//
//  ExpenseTrackerApp.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

@main
struct ExpenseTrackerApp: App {
    @State private var model: LedgerViewModel
    private let preferences: UserDefaults
    private let calendarSettings: CalendarSettingsViewModel

    init() {
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-testing") {
                let suite = "com.stefanbayne.expensetracker.uitesting"
                let defaults = UserDefaults(suiteName: suite) ?? .standard
                let folder = URL.applicationSupportDirectory.appending(path: "ExpenseTrackerUITests")
                if ProcessInfo.processInfo.arguments.contains("--reset-ui-testing") {
                    defaults.removePersistentDomain(forName: suite)
                    try? FileManager.default.removeItem(at: folder)
                }
                if ProcessInfo.processInfo.arguments.contains("--readme-gallery"),
                    let json = ProcessInfo.processInfo.environment["EXPENSE_GALLERY_LEDGER"],
                    let data = json.data(using: .utf8)
                {
                    do {
                        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                        try data.write(to: folder.appending(path: "ledger.json"), options: .atomic)
                        defaults.set(true, forKey: "hasCompletedIntroduction")
                    } catch {
                        assertionFailure("Couldn’t prepare the isolated screenshot ledger.")
                    }
                }
                preferences = defaults
                let calendar = CalendarSettingsViewModel(preferences: defaults, writer: AppleCalendarWriter())
                calendarSettings = calendar
                _model = State(
                    initialValue: LedgerViewModel(
                        store: ExpenseStore(url: folder.appending(path: "ledger.sqlite")),
                        calendarExport: calendar))
                return
            }
        #endif
        preferences = .standard
        let calendar = CalendarSettingsViewModel(preferences: .standard, writer: AppleCalendarWriter())
        calendarSettings = calendar
        _model = State(initialValue: LedgerViewModel(calendarExport: calendar))
    }

    var body: some Scene {
        WindowGroup {
            LedgerRootView(model: model, calendarSettings: calendarSettings).tint(LedgerTheme.accent)
                .defaultAppStorage(preferences).preferredColorScheme(galleryColorScheme)
        }
    }
    private var galleryColorScheme: ColorScheme? {
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-testing")
                && ProcessInfo.processInfo.arguments.contains("--readme-gallery")
            {
                return .light
            }
        #endif
        return nil
    }

}

struct LedgerRootView: View {
    @Bindable var model: LedgerViewModel
    @Bindable var calendarSettings: CalendarSettingsViewModel
    @AppStorage("hasCompletedIntroduction") private var introduced = false
    @AppStorage("transactionSounds") private var sounds = true
    @State private var reminderRevision = 0
    @State private var reminderNotice: String?
    @State private var settings = false
    @State private var saved = false
    @State private var feedback = TransactionFeedback()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            if model.phase == .loading {
                CashingView()
            } else if model.phase == .failed {
                ContentUnavailableView {
                    Label("Your ledger is safe", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text(model.error ?? "We couldn’t open your ledger.")
                } actions: {
                    Button("Try again") { Task { await model.load() } }.buttonStyle(.borderedProminent)
                }
            } else if !introduced {
                IntroductionView { introduced = true }
            } else {
                TabView {
                    Tab("Outstanding", systemImage: "tray.full") {
                        claimsNavigation { ClaimsView(model: model, mode: .outstanding) }
                    }
                    Tab("People", systemImage: "person.2") {
                        claimsNavigation { ClaimsView(model: model, mode: .people) }
                    }
                    Tab("History", systemImage: "checkmark.circle") {
                        claimsNavigation { ClaimsView(model: model, mode: .history) }
                    }
                }
                .overlay {
                    if saved {
                        SavedPennyView(isEditing: false, message: "Repayment recorded").allowsHitTesting(
                            false)
                    }
                }
            }
        }
        .background(LedgerTheme.cream.ignoresSafeArea())
        .task {
            await model.load()
            reminderRevision += 1
        }
        .task(id: model.claims) {
            guard model.phase == .ready, !ProcessInfo.processInfo.arguments.contains("--ui-testing") else {
                return
            }
            await ClaimReminderScheduler.shared.synchronize(model.claims)
            reminderNotice = ClaimReminderScheduler.shared.schedulingError
        }
        .task(id: reminderRevision) {
            guard model.phase == .ready, !ProcessInfo.processInfo.arguments.contains("--ui-testing") else {
                return
            }
            await ClaimReminderScheduler.shared.synchronize(model.claims)
            reminderNotice = ClaimReminderScheduler.shared.schedulingError
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            model.refreshDate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            model.synchronizeTimeZone()
            model.refreshDate()
        }
        .task(id: saved) {
            guard saved else { return }
            try? await Task.sleep(for: .milliseconds(1100))
            guard !Task.isCancelled else { return }
            saved = false
        }
        .onChange(of: model.claims) { old, new in
            guard model.phase == .ready else { return }

            let recordedNewRepayment = new.contains { claim in
                guard let previous = old.first(where: { $0.id == claim.id }) else { return false }
                return claim.repayments.contains { payment in
                    !previous.repayments.contains(where: { $0.id == payment.id })
                }
            }
            if recordedNewRepayment {
                saved = true
                feedback.saved(sound: sounds)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.synchronizeTimeZone()
                model.refreshDate()
                calendarSettings.refreshAuthorization()
                reminderRevision += 1
            }
            if phase != .active {
                feedback.stop()
                saved = false
            }
        }
        .sheet(isPresented: $settings) {
            NavigationStack {
                Form {
                    if let reminderNotice {
                        Section("Follow-up reminders") {
                            Text(reminderNotice).foregroundStyle(.secondary)
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                Link("Open notification settings", destination: url)
                            }
                        }
                    }
                    Section("Your existing ledger") {
                        NavigationLink("Spending tools") {
                            SpendingToolsView(model: model, close: { settings = false })
                        }
                        Text(
                            "Your purchases, budgets and bill plans are preserved. Open a purchase from the claim editor to track its reimbursement."
                        )
                        .font(.footnote).foregroundStyle(.secondary)
                    }
                    Section("Make it yours") { Toggle("Transaction sounds", isOn: $sounds) }
                    CalendarSettingsSection(model: calendarSettings)
                    Section("Help and privacy") {
                        NavigationLink("Privacy policy") {
                            BundledDocumentView(title: "Privacy policy", resource: "PrivacyPolicy")
                        }
                        NavigationLink("Help") {
                            BundledDocumentView(title: "Help", resource: "Support")
                        }
                        if let email = URL(string: "mailto:stefanbusiness95@gmail.com") {
                            Link("Contact support", destination: email)
                        }
                        NavigationLink("Acknowledgments") {
                            BundledDocumentView(title: "Acknowledgments", resource: "Acknowledgments")
                        }
                    }
                    Section {
                        Button("Replay introduction") {
                            introduced = false
                            settings = false
                        }
                    }
                    Section {
                        Text(
                            "Your ledger is stored on this device. Apple Calendar copies are optional. Amounts are recorded in USD for this first version."
                        ).foregroundStyle(.secondary)
                    }
                }.navigationTitle("Settings").toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { settings = false } }
                }
            }
        }
    }

    private func claimsNavigation<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content().toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        settings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
        }
    }

}

/// Keeps existing spending records and tools reachable while claims become the main workflow.
struct SpendingToolsView: View {
    let model: LedgerViewModel
    let close: () -> Void
    var selected: SpendingTool? = nil
    @State private var addingExpense = false
    @State private var showingCalendarNotice = false

    var body: some View {
        Group {
            if let selected {
                screen(selected)
            } else {
                List {
                    ForEach(SpendingTool.allCases) { tool in
                        if tool == .budgets {
                            Button("Budgets") { showingBudgets = true }
                        } else {
                            NavigationLink(tool.settingsTitle) { screen(tool) }
                        }
                    }
                    Button("Add purchase") { addingExpense = true }
                }
                .navigationTitle("Spending tools")
                .toolbar { spendingToolbar }
            }
        }
        .sheet(isPresented: $showingBudgets) { BudgetOverviewView(model: model) }
        .sheet(
            isPresented: $addingExpense,
            onDismiss: {
                showingCalendarNotice = model.calendarNotice != nil
            }
        ) {
            ExpenseEditorView(model: model) { addingExpense = false }
        }
        .onChange(of: model.calendarNotice) { _, notice in
            if !addingExpense { showingCalendarNotice = notice != nil }
        }
        .alert("Apple Calendar", isPresented: $showingCalendarNotice) {
            Button("OK") { model.calendarNotice = nil }
        } message: {
            Text(model.calendarNotice ?? "")
        }
    }
    @State private var showingBudgets = false

    private func screen(_ tool: SpendingTool) -> some View {
        Group {
            switch tool {
            case .purchases: ActivityView(model: model, add: { addingExpense = true })
            case .calendar: SpendingCalendarView(model: model) {}
            case .insights: InsightsView(model: model)
            case .places: PlacesView(model: model)
            case .bills: BillsView(model: model)
            case .budgets: BudgetOverviewView(model: model)
            }
        }.toolbar { spendingToolbar }
    }
    @ToolbarContentBuilder
    private var spendingToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                addingExpense = true
            } label: {
                Image(systemName: "plus")
            }
            .accessibilityLabel("Add expense")
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Done", action: close)
        }
    }

}
