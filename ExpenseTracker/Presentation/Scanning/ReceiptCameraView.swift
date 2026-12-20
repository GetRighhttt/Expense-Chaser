//
//  ReceiptCameraView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import ImageIO
import SwiftUI
import UIKit

/// Adapts Coin's system photo-capture flow without saving to Photos or retaining a preview.
struct ReceiptCameraView: UIViewControllerRepresentable {
    let onCapture: (ReceiptScanPhoto?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCapture: onCapture) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onCapture: (ReceiptScanPhoto?) -> Void

        init(onCapture: @escaping (ReceiptScanPhoto?) -> Void) { self.onCapture = onCapture }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onCapture(nil) }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            guard
                let image = info[.originalImage] as? UIImage,
                let data = image.jpegData(compressionQuality: 0.85)
            else {
                onCapture(nil)
                return
            }

            onCapture(
                ReceiptScanPhoto(data: data, orientation: image.imageOrientation.receiptOrientation.rawValue))
        }
    }
}

extension UIImage.Orientation {
    fileprivate var receiptOrientation: CGImagePropertyOrientation {
        switch self {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
