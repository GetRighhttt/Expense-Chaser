//
//  ClaimReminderScheduler.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//

import Foundation
import UserNotifications

/// Notification operations abstracted so reconciliation can be tested without system permission prompts.
@MainActor
protocol ClaimNotificationBackend {
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool

    func pendingNotificationRequests() async -> [UNNotificationRequest]

    func removePendingNotificationRequests(withIdentifiers identifiers: [String])

    func authorizationStatus() async -> UNAuthorizationStatus

    func add(_ request: UNNotificationRequest) async throws
}

@MainActor
private final class SystemClaimNotifications: ClaimNotificationBackend {
    let center = UNUserNotificationCenter.current()

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        try await center.requestAuthorization(options: options)
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests()
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    func add(_ request: UNNotificationRequest) async throws { try await center.add(request) }
}

/// Reconciles local reminders without prompting on launch or exposing financial details on the lock screen.
@MainActor
final class ClaimReminderScheduler {
    static let shared = ClaimReminderScheduler()
    private let center: any ClaimNotificationBackend
    private let prefix = "expense-chaser.claim."
    private var revision = 0
    private var reconciliation: Task<Void, Never>?
    private(set) var schedulingError: String?

    init(center: (any ClaimNotificationBackend)? = nil) {
        self.center = center ?? SystemClaimNotifications()
    }

    /// Call only after an explicit user action enabling a reminder.
    /// Returns false when permission is denied or cannot be requested.
    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    /// Replaces this app feature's pending reminders from the latest committed ledger.
    /// No permission dialog is shown. Paid, deleted, cleared, or expired claims lose pending reminders.
    /// Scheduling failures are exposed through `schedulingError`; saved claims remain intact.
    func synchronize(_ claims: [ReimbursementClaim]) async {
        revision += 1
        let currentRevision = revision
        let previous = reconciliation

        let task = Task { [weak self] in
            await previous?.value
            guard let self, self.revision == currentRevision else { return }
            await self.reconcile(claims, revision: currentRevision)
        }

        reconciliation = task
        await task.value
        if revision == currentRevision { reconciliation = nil }
    }

    private func reconcile(_ claims: [ReimbursementClaim], revision currentRevision: Int) async {
        schedulingError = nil
        let pending = await center.pendingNotificationRequests()
        guard revision == currentRevision else { return }

        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })

        let status = await center.authorizationStatus()
        guard revision == currentRevision else { return }

        let scheduled = claims.filter { !$0.isPaid && ($0.followUpDate ?? .distantPast) > .now }
            .sorted { ($0.followUpDate ?? .distantFuture) < ($1.followUpDate ?? .distantFuture) }
        guard status == .authorized || status == .provisional else {
            if !scheduled.isEmpty {
                schedulingError =
                    "Follow-up reminders are saved, but notifications are disabled. Enable them in iPhone Settings."
            }
            return
        }

        // iOS caps pending local notifications. Keep the nearest reminders within that limit.
        for claim in scheduled.prefix(60) {
            guard revision == currentRevision, let date = claim.followUpDate else { return }

            let content = UNMutableNotificationContent()
            content.title = "Expense Chaser"
            content.body = "You have a reimbursement to follow up on."
            content.sound = .default
            var components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second], from: date)
            components.timeZone = .current
            let request = UNNotificationRequest(
                identifier: prefix + claim.id.uuidString, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
            do {
                try await center.add(request)
            } catch {
                schedulingError =
                    "Your claim is saved, but its reminder couldn’t be scheduled. Please try again."
            }
        }
    }
}
