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
                "Presentation/Calendar/SpendingCalendarView.swift",
                "Presentation/Calendar/Animation+CalendarMotion.swift",
                "Presentation/Calendar/ExpenseAgendaView.swift",
                "Presentation/Calendar/CalendarSettingsSection.swift", "Data/AppleCalendarWriter.swift",
                "Presentation/Places", "Presentation/Bills", "Presentation/Budgets",
                "Presentation/Reimbursements/ClaimsView.swift",
                "Presentation/Reimbursements/ClaimDetailView.swift",
                "Presentation/Reimbursements/ReceiptPreview.swift",
                "Data/ReceiptCameraAccess.swift", "Presentation/Scanning/ReceiptCameraView.swift",
                "Presentation/Scanning/ReceiptScanView.swift",
                "Presentation/Insights/InsightsView.swift",
                "Presentation/Insights/InsightsTransactionsView.swift",
                "Presentation/Activity/ActivityView.swift", "Presentation/Activity/ExpenseEditorView.swift",
            ],
            sources: [
                "Domain", "Data/ClaimReminderScheduler.swift", "Data/ClaimReceiptStore.swift",
                "Data/ExpenseStore.swift", "Data/CoreDataLedger.swift",
                "Data/LedgerCoreDataModel.swift", "Data/LegacyLedgerArchive.swift",
                "Data/ReceiptTextRecognizing.swift", "Data/VisionReceiptReader.swift",
                "Presentation/Scanning/ReceiptScanViewModel.swift", "Presentation/Concurrency",
                "Presentation/Reimbursements/ClaimEditorViewModel.swift",
                "Presentation/Reimbursements/ClaimsViewModel.swift",
                "Presentation/Calendar/CalendarSettingsViewModel.swift",
                "Presentation/Activity/LedgerViewModel.swift",
                "Presentation/Activity/ExpenseHeaderScene.swift",
                "Presentation/Insights/InsightsViewModel.swift",
            ]
        ),
        .testTarget(
            name: "ExpenseCoreTests", dependencies: ["ExpenseCore"], path: "Tests",
            resources: [.process("Fixtures")]),
    ],
    swiftLanguageModes: [.v5]
)
