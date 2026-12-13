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
                if
                    ProcessInfo.processInfo.arguments.contains("--readme-gallery"),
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
    @State private var addingExpense = false
    @State private var settings = false
    @State private var saved = false
    @State private var showingCalendarNotice = false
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
                    Tab("Activity", systemImage: "list.bullet.rectangle") {
                        ledgerNavigation { ActivityView(model: model, add: { addingExpense = true }) }
                    }
                    Tab("Calendar", systemImage: "calendar") {
                        ledgerNavigation {
                            SpendingCalendarView(model: model) { feedback.saved(sound: sounds) }
                        }
                    }
                    Tab("Insights", systemImage: "chart.xyaxis.line") {
                        ledgerNavigation { InsightsView(model: model) }
                    }
                    Tab("Places", systemImage: "map") {
                        ledgerNavigation { PlacesView(model: model) }
                    }
                }
                .overlay { if saved { SavedPennyView(isEditing: false).allowsHitTesting(false) } }
            }
        }
        .background(LedgerTheme.cream.ignoresSafeArea())
        .task { await model.load() }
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
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.synchronizeTimeZone()
                model.refreshDate()
                calendarSettings.refreshAuthorization()
            }
            if phase != .active {
                feedback.stop()
                saved = false
            }
        }
        .sheet(
            isPresented: $addingExpense, onDismiss: { showingCalendarNotice = model.calendarNotice != nil }
        ) {
            ExpenseEditorView(model: model) {
                addingExpense = false
                saved = true
                feedback.saved(sound: sounds)
            }
        }
        .alert("Apple Calendar", isPresented: $showingCalendarNotice) {
            Button("OK") { model.calendarNotice = nil }
        } message: {
            Text(model.calendarNotice ?? "")
        }
        .sheet(isPresented: $settings) {
            NavigationStack {
                Form {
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
    private func ledgerNavigation<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content().toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        addingExpense = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add expense")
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
