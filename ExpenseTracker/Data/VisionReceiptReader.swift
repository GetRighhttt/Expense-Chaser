//
//  VisionReceiptReader.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import ImageIO
import Vision

/// Runs Vision on a background actor, keeping capture bytes local and short-lived.
actor VisionReceiptReader: ReceiptTextRecognizing {
    /// Recognizes high-confidence lines with accurate OCR and the captured image's orientation.
    /// Cancellation prevents publication; synchronous Vision work releases its image when it returns.
    func recognize(_ photo: ReceiptScanPhoto) async throws -> [String] {
        try Task.checkCancellation()
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US"]
        let orientation = CGImagePropertyOrientation(rawValue: photo.orientation) ?? .up
        let handler = VNImageRequestHandler(data: photo.data, orientation: orientation, options: [:])
        try handler.perform([request])
        try Task.checkCancellation()
        let fragments = (request.results ?? []).compactMap { observation -> (text: String, bounds: CGRect)? in
            guard let text = observation.topCandidates(1).first, text.confidence >= 0.45 else { return nil }
            return (text.string, observation.boundingBox)
        }.sorted { $0.bounds.midY > $1.bounds.midY }
        // Vision can return a label and its right-aligned amount as separate observations.
        // Rejoin only fragments on the same physical row before classifying total/subtotal/tax.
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
