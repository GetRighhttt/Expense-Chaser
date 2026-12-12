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
    private var recognition: Task<Void, Never>?
    private var generation = UUID()

    init(reader: any ReceiptTextRecognizing, camera: any ReceiptCameraAuthorizing, locale: Locale = .current)
    {
        self.reader = reader
        self.camera = camera
        self.locale = locale
    }

    /// A valid positive USD amount can fill the editor; this never saves an expense.
    var confirmedCents: Int? { phase == .reading ? nil : ExpenseRules.cents(from: amount, locale: locale) }

    /// Checks availability before requesting permission, returning false after cancellation or denial.
    func canOpenCamera() async -> Bool {
        guard !Task.isCancelled, !requestingCamera, phase != .reading else { return false }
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
    /// - Returns: The owned task, allowing callers to await completion without owning its lifecycle.
    @discardableResult
    func read(_ photo: ReceiptScanPhoto) -> Task<Void, Never> {
        cancel()
        let requestID = generation
        phase = .reading
        let reader = reader
        let task = Task { [weak self] in
            do {
                let lines = try await reader.recognize(photo)
                guard !Task.isCancelled, let self, self.generation == requestID else { return }
                let amounts = ReceiptAmountRules.candidates(in: lines)
                self.candidates = amounts.map { value in
                    Candidate(
                        id: value.id, cents: value.cents,
                        amount: (Decimal(value.cents) / 100).formatted(
                            .currency(code: "USD").locale(self.locale)),
                        context: value.context, note: Self.note(for: value.kind))
                }
                self.phase = .ready
                self.recognition = nil
                if amounts.count == 1, let only = amounts.first, only.kind == .price || only.kind == .total {
                    self.select(only.id)
                } else if amounts.isEmpty {
                    self.notice =
                        ReceiptAmountRules.containsUnsupportedCurrency(in: lines)
                        ? "This version records USD. A different currency was detected; enter a USD amount manually."
                        : "No clear amount was found. Try a sharper photo, or enter the amount manually."
                } else {
                    self.notice =
                        "Choose the final total. Subtotal, tax, tip, and payment amounts can differ."
                }
            } catch {
                guard !Task.isCancelled, let self, self.generation == requestID else { return }
                self.phase = .idle
                self.recognition = nil
                self.notice = "The photo couldn’t be read. Try again, or enter the amount manually."
            }
        }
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
        recognition?.cancel()
        recognition = nil
        phase = .idle
        candidates = []
        selectedID = nil
        amount = ""
        notice = nil
        offersSettings = false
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
