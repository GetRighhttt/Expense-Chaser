//
//  VisionReceiptReader.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import ImageIO
import Vision

/// Runs each scan independently off the caller’s actor, keeping capture bytes local and short-lived.
struct VisionReceiptReader: ReceiptTextRecognizing {
    /// Recognizes high-confidence lines with accurate OCR and the captured image's orientation.
    /// Cancellation asks Vision to stop; synchronous work releases its image when it returns.
    /// A new scan does not wait behind a cancelled request on a shared actor.
    func recognize(_ photo: ReceiptScanPhoto) async throws -> [String] {
        let cancellation = ReceiptRecognitionCancellation()
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            return try Self.lines(in: photo, cancellation: cancellation)
        }
        return try await withTaskCancellationHandler {
            try await worker.value
        } onCancel: {
            worker.cancel()
            cancellation.cancel()
        }
    }

    private static func lines(in photo: ReceiptScanPhoto, cancellation: ReceiptRecognitionCancellation) throws
        -> [String]
    {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US"]
        try cancellation.register(request)
        defer { cancellation.clear() }
        try Task.checkCancellation()
        let orientation = CGImagePropertyOrientation(rawValue: photo.orientation) ?? .up
        let handler = VNImageRequestHandler(data: photo.data, orientation: orientation, options: [:])
        try handler.perform([request])
        try Task.checkCancellation()
        return lines(from: request.results ?? [])
    }

    /// Rejoins text and right-aligned amounts before classifying receipt totals.
    private static func lines(from observations: [VNRecognizedTextObservation]) -> [String] {
        let fragments = observations.compactMap { observation -> (text: String, bounds: CGRect)? in
            guard let text = observation.topCandidates(1).first, text.confidence >= 0.45 else { return nil }

            return (text.string, observation.boundingBox)
        }.sorted { $0.bounds.midY > $1.bounds.midY }
        // Vision can return a label and its amount separately; merge only the same physical row.
        var rows: [[(text: String, bounds: CGRect)]] = []
        for fragment in fragments {
            if let index = rows.lastIndex(where: { row in
                guard let anchor = row.first else { return false }
                return abs(anchor.bounds.midY - fragment.bounds.midY)
                    <= min(anchor.bounds.height, fragment.bounds.height) * 0.6
            }) {
                rows[index].append(fragment)
            } else {
                rows.append([fragment])
            }
        }
        return rows.map { row in
            row.sorted { $0.bounds.minX < $1.bounds.minX }.map(\.text).joined(separator: " ")
        }
    }
}

/// Synchronizes cancellation with request creation without holding a lock during Vision work.
private final class ReceiptRecognitionCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var request: VNRequest?
    private var isCancelled = false

    func register(_ request: VNRequest) throws {
        lock.lock()
        defer { lock.unlock() }
        guard !isCancelled else { throw CancellationError() }
        self.request = request
    }

    func cancel() {
        lock.lock()
        isCancelled = true
        let activeRequest = request
        lock.unlock()
        activeRequest?.cancel()
    }

    func clear() {
        lock.lock()
        request = nil
        lock.unlock()
    }
}
