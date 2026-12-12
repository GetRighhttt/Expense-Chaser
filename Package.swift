// swift-tools-version: 6.0
//
//  Package.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import PackageDescription

let package = Package(
    name: "ExpenseCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "ExpenseCore", targets: ["ExpenseCore"])],
    targets: [
        .target(
            name: "ExpenseCore",
            path: "ExpenseTracker",
            exclude: [
                "App", "Resources", "Presentation/Settings", "Presentation/Shared", "Presentation/Onboarding",
                "Presentation/Settings",
                "Presentation/Calendar/SpendingCalendarView.swift",
                "Presentation/Calendar/Animation+CalendarMotion.swift",
                "Presentation/Calendar/ExpenseAgendaView.swift",
                "Presentation/Calendar/CalendarSettingsSection.swift", "Data/AppleCalendarWriter.swift",
                "Presentation/Places", "Presentation/Bills", "Presentation/Budgets",
                "Presentation/Insights/InsightsView.swift",
                "Presentation/Insights/InsightsTransactionsView.swift",
                "Presentation/Activity/ActivityView.swift", "Presentation/Activity/ExpenseEditorView.swift",
            ],
            sources: [
                "Domain", "Data/ExpenseStore.swift", "Data/CoreDataLedger.swift",
                "Data/LedgerCoreDataModel.swift", "Data/LegacyLedgerArchive.swift",
                "Presentation/Calendar/CalendarSettingsViewModel.swift",
                "Presentation/Activity/LedgerViewModel.swift",
                "Presentation/Activity/ExpenseHeaderScene.swift",
                "Presentation/Insights/InsightsViewModel.swift",
            ]
        ),
        .testTarget(name: "ExpenseCoreTests", dependencies: ["ExpenseCore"], path: "Tests"),
    ],
    swiftLanguageModes: [.v5]
)
