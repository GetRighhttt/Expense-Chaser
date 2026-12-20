//
//  ReceiptTextRecognizing.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

/// Transient camera bytes and EXIF orientation, never written to a file or ledger record.
struct ReceiptScanPhoto: Sendable {
    let data: Data
    let orientation: UInt32
}

/// Reads text locally; implementations must not persist, log, or upload the captured image.
/// Cancellation should stop recognition where supported. Callers must discard late results;
/// synchronous system work can retain transient image bytes until it returns.
protocol ReceiptTextRecognizing: Sendable {
    func recognize(_ photo: ReceiptScanPhoto) async throws -> [String]
}

/// Camera permission boundary, kept separate from UIKit so permission recovery can be tested.
@MainActor
protocol ReceiptCameraAuthorizing {
    var isAvailable: Bool { get }
    var authorization: ReceiptCameraAuthorization { get }

    func requestAccess() async -> Bool
}

enum ReceiptCameraAuthorization {
    case notDetermined, authorized, denied
}
