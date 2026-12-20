//
//  ReceiptScanViewModel.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Observation

/// Owns permission requests, cancellable recognition, and display-ready amount choices.
/// Captured bytes live only in the active recognition task and never become ViewModel or ledger state.
@MainActor @Observable
final class ReceiptScanViewModel {
    struct Candidate: Identifiable {
        let id: String
        let cents: Int
        let amount: String
        let context: String
        let note: String
    }
    enum Phase { case idle, reading, ready }

    var amount = ""
    private(set) var phase: Phase = .idle
    private(set) var candidates: [Candidate] = []
    private(set) var selectedID: String?
    private(set) var notice: String?
    private(set) var offersSettings = false
    private(set) var requestingCamera = false
    private let reader: any ReceiptTextRecognizing
    private let camera: any ReceiptCameraAuthorizing
    private let locale: Locale
    private let waitForDeadline: @Sendable () async throws -> Void
    private let taskScope = ViewModelTaskScope()
    private var deadline: Task<Void, Never>?
    private var recognition: Task<Void, Never>?
    private var generation = UUID()

    /// - Parameter waitForDeadline: Cancellable five-second wait, replaceable for deterministic tests.
    init(
        reader: any ReceiptTextRecognizing, camera: any ReceiptCameraAuthorizing, locale: Locale = .current,
        waitForDeadline: @escaping @Sendable () async throws -> Void = {
            try await Task.sleep(for: .seconds(5))
        }
    ) {
        self.reader = reader
        self.camera = camera
        self.locale = locale
        self.waitForDeadline = waitForDeadline
    }

    /// A valid positive USD amount can fill the editor; this never saves an expense.
    var confirmedCents: Int? { phase == .reading ? nil : ExpenseRules.cents(from: amount, locale: locale) }

    /// Checks availability before requesting permission, returning false after cancellation or denial.
    func canOpenCamera() async -> Bool {
        guard
            !Task.isCancelled,
            !requestingCamera,
            phase != .reading
        else {
            return false
        }

        notice = nil
        offersSettings = false
        guard camera.isAvailable else {
            notice = "A camera isn’t available here. You can enter the amount manually."
            return false
        }

        let requestID = generation
        requestingCamera = true
        defer { requestingCamera = false }
        let allowed: Bool
        switch camera.authorization {
        case .authorized: allowed = true
        case .denied: allowed = false
        case .notDetermined: allowed = await camera.requestAccess()
        }

        guard !Task.isCancelled, generation == requestID else { return false }

        if !allowed {
            notice = "Camera access is off. Allow it in iPhone Settings, or enter the amount manually."
            offersSettings = true
        }
        return allowed
    }

    /// Replaces any earlier scan and publishes only the latest uncancelled result.
    /// A separate five-second deadline restores editing even if the reader ignores cancellation.
    /// - Returns: The owned task, allowing callers to await completion without owning its lifecycle.
    @discardableResult
    func read(_ photo: ReceiptScanPhoto) -> Task<Void, Never> {
        cancel()

        let requestID = generation
        phase = .reading
        let reader = reader
        startDeadline(for: requestID)

        let task = Task.scoped(
            to: taskScope,
            operation: {
                try await reader.recognize(photo)
            },
            onSuccess: { [weak self] lines in
                self?.finishReading(lines, for: requestID)
            },
            onFailure: { [weak self] _ in
                self?.failReading(for: requestID)
            }
        )
        recognition = task
        return task
    }

    /// Copies a selected candidate into the editable USD field, preserving the user's final confirmation.
    func select(_ id: String) {
        guard let candidate = candidates.first(where: { $0.id == id }) else { return }

        selectedID = id
        amount = (Decimal(candidate.cents) / 100).formatted(
            .number.locale(locale).precision(.fractionLength(2)).grouping(.never))
    }

    /// Invalidates in-flight permission/recognition results and discards all transient scan suggestions.
    func cancel() {
        generation = UUID()
        taskScope.cancelAll()
        deadline = nil
        recognition = nil
        phase = .idle
        candidates = []
        selectedID = nil
        amount = ""

        notice = nil
        offersSettings = false
    }

    private func startDeadline(for requestID: UUID) {
        let waitForDeadline = waitForDeadline
        deadline = Task.scoped(to: taskScope) { [weak self] in
            do { try await waitForDeadline() } catch { return }
            self?.expireReading(for: requestID)
        }
    }

    /// Restores editing without waiting for synchronous Vision work to stop.
    private func expireReading(for requestID: UUID) {
        guard
            !Task.isCancelled,
            generation == requestID,
            phase == .reading
        else {
            return
        }
        generation = UUID()
        recognition?.cancel()
        recognition = nil
        deadline = nil
        phase = .idle
        notice = "Oops! Couldn’t catch that total. Try another photo, or enter the amount manually."
    }

    private func finishReading(_ lines: [String], for requestID: UUID) {
        guard !Task.isCancelled, generation == requestID else { return }
        deadline?.cancel()
        deadline = nil
        let amounts = ReceiptAmountRules.candidates(in: lines)
        candidates = amounts.map { candidate(for: $0) }
        phase = .ready
        recognition = nil

        if amounts.isEmpty {
            notice = emptyScanNotice(for: lines)
            return
        }
        if amounts.count == 1, let only = amounts.first, only.kind == .price || only.kind == .total {
            select(only.id)
            return
        }
        notice = "Choose the final total. Subtotal, tax, tip, and payment amounts can differ."
    }

    private func emptyScanNotice(for lines: [String]) -> String {
        if ReceiptAmountRules.containsUnsupportedCurrency(in: lines) {
            return "This version records USD. A different currency was detected; enter a USD amount manually."
        }
        return "No clear amount was found. Try a sharper photo, or enter the amount manually."
    }

    private func candidate(for value: ReceiptAmount) -> Candidate {
        Candidate(
            id: value.id, cents: value.cents,
            amount: (Decimal(value.cents) / 100).formatted(.currency(code: "USD").locale(locale)),
            context: value.context, note: Self.note(for: value.kind))
    }

    private func failReading(for requestID: UUID) {
        guard !Task.isCancelled, generation == requestID else { return }
        deadline?.cancel()
        deadline = nil
        phase = .idle
        recognition = nil
        notice = "The photo couldn’t be read. Try again, or enter the amount manually."
    }

    private static func note(for kind: ReceiptAmount.Kind) -> String {
        switch kind {
        case .total: "Total — check before using"
        case .price: "Possible price"
        case .subtotal: "Subtotal — may exclude tax or tip"
        case .tax: "Tax only"
        case .tip: "Tip only"
        case .payment: "Payment — may differ from the total"
        case .change: "Change — not the purchase total"
        }
    }
}
