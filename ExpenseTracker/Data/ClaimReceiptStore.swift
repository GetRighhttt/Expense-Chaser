//
//  ClaimReceiptStore.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//

import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

/// Stores explicitly attached receipts separately from transient OCR input.
enum ClaimReceiptStore {
    static let maximumBytes = 15 * 1024 * 1024
    private static var folder: URL {
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-testing") {
                return URL.applicationSupportDirectory.appending(
                    path: "ExpenseTrackerUITests/Receipts", directoryHint: .isDirectory)
            }
        #endif
        return URL.applicationSupportDirectory.appending(
            path: "ExpenseTracker/Receipts", directoryHint: .isDirectory)
    }

    /// Validates the selected content and writes a protected, uniquely named local copy.
    static func save(_ data: Data, type: UTType, directory: URL? = nil) throws -> String {
        let folder = directory ?? self.folder
        guard !data.isEmpty, data.count <= maximumBytes else { throw ReceiptError.size }

        let suffix: String
        if type.conforms(to: .pdf), let document = PDFDocument(data: data), document.pageCount > 0 {
            suffix = "pdf"
        } else if type.conforms(to: .image),
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let identifier = CGImageSourceGetType(source),
            let imageType = UTType(identifier as String),
            [UTType.jpeg, .png, .heic].contains(imageType),
            CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 1600,
                ] as CFDictionary) != nil
        {
            suffix = imageType == .png ? "png" : imageType == .heic ? "heic" : "jpg"
        } else {
            throw ReceiptError.type
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = UUID().uuidString + "." + suffix
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
            options.insert(.completeFileProtectionUntilFirstUserAuthentication)
        #endif
        try data.write(to: folder.appending(path: name), options: options)
        return name
    }

    /// Only generated receipt names can resolve inside the app's receipt directory.
    static func url(_ name: String, directory: URL? = nil) -> URL? {
        let value = name as NSString
        guard value.lastPathComponent == name, UUID(uuidString: value.deletingPathExtension) != nil,
            ["jpg", "png", "heic", "pdf"].contains(value.pathExtension)
        else { return nil }
        return (directory ?? folder).appending(path: name)
    }

    static func remove(_ name: String, directory: URL? = nil) {
        if let url = url(name, directory: directory) { try? FileManager.default.removeItem(at: url) }
    }
    enum ReceiptError: LocalizedError {
        case size, type
        var errorDescription: String? {
            self == .size ? "Choose a receipt smaller than 15 MB." : "Choose a readable image or PDF receipt."
        }
    }
}
