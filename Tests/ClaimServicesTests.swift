//
//  ClaimServicesTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//
import Foundation
import PDFKit
import Testing
import UniformTypeIdentifiers
import UserNotifications

@testable import ExpenseCore

@MainActor
private final class FakeClaimNotifications: ClaimNotificationBackend {
    var requests: [UNNotificationRequest] = []
    var status: UNAuthorizationStatus = .authorized
    var prompts = 0
    var addStarted = false
    var resumeAdd: CheckedContinuation<Void, Never>?
    var pauseAdd = false

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        prompts += 1
        return status == .authorized
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] { requests }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        requests.removeAll { identifiers.contains($0.identifier) }
    }

    func authorizationStatus() async -> UNAuthorizationStatus { status }

    func add(_ request: UNNotificationRequest) async throws {
        addStarted = true
        if pauseAdd { await withCheckedContinuation { resumeAdd = $0 } }
        requests.append(request)
    }
}

struct ClaimServicesTests {
    @MainActor @Test func remindersReconcileWithoutPromptingAndKeepPrivate() async throws {
        let backend = FakeClaimNotifications()
        let unrelated = UNNotificationRequest(
            identifier: "other-feature", content: UNMutableNotificationContent(), trigger: nil)
        backend.requests = [unrelated]
        let scheduler = ClaimReminderScheduler(center: backend)
        var claim = ReimbursementClaim(
            title: "Secret hotel", payer: "Private person", cents: 100,
            date: .now, followUpDate: .now.addingTimeInterval(3600))
        await scheduler.synchronize([claim])

        #expect(backend.prompts == 0)
        #expect(backend.requests.count == 2)
        let reminder = try #require(backend.requests.first { $0.identifier != "other-feature" })

        #expect(!reminder.content.body.contains(claim.title))
        #expect(!reminder.content.body.contains(claim.payer))
        claim.repayments = [ClaimRepayment(cents: 100, date: .now)]
        await scheduler.synchronize([claim])

        #expect(backend.requests.map(\.identifier) == ["other-feature"])
        backend.status = .denied
        claim.repayments = []
        await scheduler.synchronize([claim])

        #expect(backend.requests.count == 1)
        #expect(backend.prompts == 0)
        #expect(await !scheduler.requestAuthorization())
        #expect(backend.prompts == 1)
    }

    @MainActor @Test func deletionWaitsForInFlightSchedulingThenCancelsIt() async {
        let backend = FakeClaimNotifications()
        backend.pauseAdd = true
        let scheduler = ClaimReminderScheduler(center: backend)
        let claim = ReimbursementClaim(
            title: "Travel", payer: "Acme", cents: 100,
            date: .now, followUpDate: .now.addingTimeInterval(3600))
        let first = Task { await scheduler.synchronize([claim]) }
        while !backend.addStarted { await Task.yield() }
        let second = Task { await scheduler.synchronize([]) }
        await Task.yield()
        backend.resumeAdd?.resume()
        await first.value
        await second.value

        #expect(backend.requests.isEmpty)
    }

    @Test func receiptsRejectMalformedContentAndUnsafeNames() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: (any Error).self) {
            try ClaimReceiptStore.save(Data("%PDF-broken".utf8), type: .pdf, directory: folder)
        }
        #expect(throws: (any Error).self) {
            try ClaimReceiptStore.save(Data("broken".utf8), type: .png, directory: folder)
        }
        #expect(throws: (any Error).self) {
            try ClaimReceiptStore.save(
                Data(repeating: 0, count: ClaimReceiptStore.maximumBytes + 1), type: .jpeg, directory: folder)
        }
        #expect(ClaimReceiptStore.url("../receipt.pdf", directory: folder) == nil)
        #expect(ClaimReceiptStore.url(UUID().uuidString + ".exe", directory: folder) == nil)
        let document = PDFDocument()
        document.insert(PDFPage(), at: 0)
        let data = try #require(document.dataRepresentation())
        let filename = try ClaimReceiptStore.save(data, type: .pdf, directory: folder)
        let url = try #require(ClaimReceiptStore.url(filename, directory: folder))

        #expect(try Data(contentsOf: url) == data)
        ClaimReceiptStore.remove(filename, directory: folder)

        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}
