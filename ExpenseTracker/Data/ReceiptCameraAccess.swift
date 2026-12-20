//
//  ReceiptCameraAccess.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import AVFoundation
import UIKit

/// Requests camera access only after the user chooses Open Camera; never requests photo-library access.
@MainActor
struct ReceiptCameraAccess: ReceiptCameraAuthorizing {
    var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    var authorization: ReceiptCameraAuthorization {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .authorized
        case .notDetermined: .notDetermined
        default: .denied
        }
    }

    func requestAccess() async -> Bool { await AVCaptureDevice.requestAccess(for: .video) }
}
