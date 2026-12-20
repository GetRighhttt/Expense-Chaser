//
//  ReceiptScanTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Testing

@testable import ExpenseCore

struct ReceiptScanTests {
    @Test func totalsRankAheadOfSubtotalTaxAndTenderedCash() {
        let result = ReceiptAmountRules.candidates(in: [
            "SUBTOTAL 10.99", "TAX 0.88", "TOTAL USD 11.87", "CASH $20.00", "CHANGE $8.13",
        ])
        #expect(result.map(\.cents) == [1187, 1099, 88, 2000, 813])
        #expect(result.map(\.kind) == [.total, .subtotal, .tax, .payment, .change])
    }

    @Test func nonPricesAndUnsupportedCurrenciesAreNotSilentlyConvertedToUSD() {
        #expect(
            ReceiptAmountRules.candidates(in: [
                "DATE 12/12/26", "Order 123.45", "TAX RATE 7.50%", "$-4.50", "-$2.50", "- $ 2.50",
                "- USD 2.50", "(USD 3.50)", "8.50-", "($8.50)", "0.00",
                "555.123.4567",
            ]).isEmpty)
        #expect(ReceiptAmountRules.candidates(in: ["EUR", "TOTAL 12.34"]).isEmpty)
        #expect(ReceiptAmountRules.candidates(in: ["Total £12.34"]).isEmpty)
        #expect(ReceiptAmountRules.candidates(in: ["CAD $12.34"]).isEmpty)
        #expect(ReceiptAmountRules.candidates(in: ["TOTAL ₩12.34"]).isEmpty)
        #expect(ReceiptAmountRules.candidates(in: ["C$", "TOTAL 12.34"]).isEmpty)
    }

    @Test func decimalAndCurrencyMarkersRemainExactWithoutGuessingBareIntegers() {
        let result = ReceiptAmountRules.candidates(in: ["$1,234.56", "USD 12", "12,34", "12345", "$1,234"])

        #expect(result.map(\.cents) == [123456, 1200, 1234, 123400])
        #expect(ReceiptAmountRules.candidates(in: ["$9999999999.99"]).isEmpty)
    }

    @Test @MainActor func multipleAmountsRequireAChoiceAndUserMayEditBeforeApplying() async {
        let model = ReceiptScanViewModel(
            reader: StubReader(lines: ["Subtotal 10.99", "Tax 0.88", "Total 11.87"]), camera: StubCamera(),
            locale: Locale(identifier: "en_US"))
        await model.read(photo()).value

        #expect(model.phase == .ready)
        #expect(model.amount.isEmpty)
        #expect(model.confirmedCents == nil)
        #expect(model.candidates.first?.note == "Total — check before using")
        model.select(model.candidates[0].id)

        #expect(model.confirmedCents == 1187)
        model.amount = "13.00"
        #expect(model.confirmedCents == 1300)
        model.amount = "-1"
        #expect(model.confirmedCents == nil)
    }

    @Test @MainActor func subtotalAloneNeedsManualChoiceAndLocaleFormattingIsPreserved() async {
        let model = ReceiptScanViewModel(
            reader: StubReader(lines: ["Subtotal 12.34"]), camera: StubCamera(),
            locale: Locale(identifier: "de_DE"))
        await model.read(photo()).value

        #expect(model.confirmedCents == nil)
        model.select(model.candidates[0].id)

        #expect(model.amount == "12,34")
        #expect(model.confirmedCents == 1234)
    }

    @Test @MainActor func deniedAndUnavailableCameraNeverRequestPermissionAgain() async {
        let camera = StubCamera()
        camera.isAvailable = false
        let model = ReceiptScanViewModel(reader: StubReader(lines: []), camera: camera)

        #expect(await !model.canOpenCamera())
        #expect(!model.offersSettings)
        #expect(camera.requests == 0)
        camera.isAvailable = true
        camera.authorization = .denied
        #expect(await !model.canOpenCamera())
        #expect(model.offersSettings)
        #expect(camera.requests == 0)
        model.amount = "4.99"
        #expect(model.confirmedCents == 499)
    }

    @Test @MainActor func firstPermissionRequestHonorsGrantAndDenial() async {
        let camera = StubCamera()
        camera.authorization = .notDetermined
        let model = ReceiptScanViewModel(reader: StubReader(lines: []), camera: camera)

        #expect(await model.canOpenCamera())
        #expect(camera.requests == 1)
        camera.permissionResult = false
        #expect(await !model.canOpenCamera())
        #expect(camera.requests == 2)
        #expect(model.offersSettings)
        #expect(!model.requestingCamera)
    }

    @Test @MainActor func permissionCompletionCannotReopenCameraAfterCancellation() async {
        let camera = StubCamera()
        camera.authorization = .notDetermined
        camera.delaysPermission = true
        let model = ReceiptScanViewModel(reader: StubReader(lines: []), camera: camera)
        let request = Task { await model.canOpenCamera() }
        await camera.waitForRequest()
        model.cancel()
        camera.completePermission(true)

        #expect(await !request.value)
        #expect(!model.requestingCamera)
        #expect(model.notice == nil)
    }

    @Test @MainActor func staleRecognitionCannotReplaceANewerScanOrSurviveCancellation() async {
        let reader = DeferredReader()
        let model = ReceiptScanViewModel(
            reader: reader, camera: StubCamera(), locale: Locale(identifier: "en_US"))
        let old = model.read(photo(1))
        await reader.waitForRequest(1)
        let latest = model.read(photo(2))
        await reader.waitForRequest(2)
        await reader.finish(2, lines: ["$20.00"])
        await latest.value
        await reader.finish(1, lines: ["$10.00"])
        await old.value

        #expect(model.confirmedCents == 2000)
        let cancelled = model.read(photo(3))
        await reader.waitForRequest(3)
        model.cancel()
        await reader.finish(3, lines: ["$30.00"])
        await cancelled.value

        #expect(model.phase == .idle)
        #expect(model.candidates.isEmpty)
        #expect(model.amount.isEmpty)
        #expect(model.confirmedCents == nil)
    }

    @Test @MainActor func unreadableAndForeignScansExplainManualFallback() async {
        let failed = ReceiptScanViewModel(reader: FailedReader(), camera: StubCamera())
        await failed.read(photo()).value

        #expect(failed.phase == .idle)
        #expect(failed.notice?.contains("Try again") == true)
        let foreign = ReceiptScanViewModel(
            reader: StubReader(lines: ["EUR", "TOTAL 12.34"]), camera: StubCamera())
        await foreign.read(photo()).value

        #expect(foreign.candidates.isEmpty)
        #expect(foreign.notice?.contains("different currency") == true)
    }

    @Test @MainActor func deadlineRestoresManualEntryAndLateResultCannotReplaceIt() async {
        let reader = DeferredReader()
        let deadline = DeferredReader()
        let tick = photo()
        let model = ReceiptScanViewModel(
            reader: reader, camera: StubCamera(), locale: Locale(identifier: "en_US"),
            waitForDeadline: { _ = try await deadline.recognize(tick) })
        let scan = model.read(photo(1))
        await reader.waitForRequest(1)
        await deadline.waitForRequest(0)
        await deadline.finish(0, lines: [])
        await reader.waitForCancellation(1)

        #expect(model.phase == .idle)
        #expect(model.candidates.isEmpty)
        #expect(
            model.notice
                == "Oops! Couldn’t catch that total. Try another photo, or enter the amount manually.")
        model.amount = "4.99"
        #expect(model.confirmedCents == 499)
        await reader.finish(1, lines: ["$99.00"])
        await scan.value

        #expect(model.confirmedCents == 499)
        #expect(model.candidates.isEmpty)
    }

    @Test @MainActor func retryCanFinishWhileExpiredReaderStillHasNotReturned() async {
        let reader = DeferredReader()
        let deadline = DeferredReader()
        let tick = photo()
        let model = ReceiptScanViewModel(
            reader: reader, camera: StubCamera(), locale: Locale(identifier: "en_US"),
            waitForDeadline: { _ = try await deadline.recognize(tick) })
        let old = model.read(photo(1))
        await reader.waitForRequest(1)
        await deadline.waitForRequest(0)
        await deadline.finish(0, lines: [])
        await reader.waitForCancellation(1)
        let retry = model.read(photo(2))
        await reader.waitForRequest(2)
        await deadline.waitForRequest(0)
        await reader.finish(2, lines: ["$20.00"])
        await retry.value
        await deadline.waitForCancellation(0)
        await deadline.finish(0, lines: [])
        await reader.finish(1, lines: ["$10.00"])
        await old.value

        #expect(model.confirmedCents == 2000)
        #expect(model.notice == nil)
    }

    @Test @MainActor func completionAndDismissalCancelTheirDeadlines() async {
        let reader = DeferredReader()
        let deadline = DeferredReader()
        let tick = photo()
        let model = ReceiptScanViewModel(
            reader: reader, camera: StubCamera(), locale: Locale(identifier: "en_US"),
            waitForDeadline: { _ = try await deadline.recognize(tick) })
        let scan = model.read(photo(1))
        await reader.waitForRequest(1)
        await deadline.waitForRequest(0)
        await reader.finish(1, lines: ["$12.00"])
        await scan.value
        await deadline.waitForCancellation(0)
        await deadline.finish(0, lines: [])

        #expect(model.confirmedCents == 1200)
        let cancelled = model.read(photo(2))
        await reader.waitForRequest(2)
        await deadline.waitForRequest(0)
        model.cancel()
        await reader.waitForCancellation(2)
        await deadline.finish(0, lines: [])
        await reader.finish(2, lines: ["$30.00"])
        await cancelled.value

        #expect(model.phase == .idle)
        #expect(model.notice == nil)
        #expect(model.confirmedCents == nil)
    }

    @Test @MainActor func recognitionFailureCancelsDeadlineAndKeepsManualFallback() async {
        let reader = DeferredReader()
        let deadline = DeferredReader()
        let tick = photo()
        let model = ReceiptScanViewModel(
            reader: reader, camera: StubCamera(),
            waitForDeadline: { _ = try await deadline.recognize(tick) })
        let scan = model.read(photo(1))
        await reader.waitForRequest(1)
        await deadline.waitForRequest(0)
        await reader.fail(1)
        await scan.value
        await deadline.waitForCancellation(0)
        await deadline.finish(0, lines: [])

        #expect(model.phase == .idle)
        #expect(model.notice == "The photo couldn’t be read. Try again, or enter the amount manually.")
        model.amount = "4.99"
        #expect(model.confirmedCents == 499)
    }

    @Test func visionRecognizesPrintedTotalInRealFixture() async throws {
        let url = try #require(Bundle.module.url(forResource: "review-receipt", withExtension: "png"))
        let photo = ReceiptScanPhoto(data: try Data(contentsOf: url), orientation: 1)
        let lines = try await VisionReceiptReader().recognize(photo)
        let candidates = ReceiptAmountRules.candidates(in: lines)

        #expect(candidates.first?.kind == .total)
        #expect(candidates.first?.cents == 1187)
        #expect(candidates.contains { $0.cents == 1099 && $0.kind == .subtotal })
    }

    private func photo(_ id: UInt8 = 0) -> ReceiptScanPhoto {
        ReceiptScanPhoto(data: Data([id]), orientation: 1)
    }
}

private struct StubReader: ReceiptTextRecognizing {
    let lines: [String]

    func recognize(_ photo: ReceiptScanPhoto) async throws -> [String] { lines }
}
private struct FailedReader: ReceiptTextRecognizing {
    struct Failure: Error {}

    func recognize(_ photo: ReceiptScanPhoto) async throws -> [String] { throw Failure() }
}

@MainActor
private final class StubCamera: ReceiptCameraAuthorizing {
    var isAvailable = true
    var authorization = ReceiptCameraAuthorization.authorized
    var requests = 0
    var delaysPermission = false
    var permissionResult = true
    private var permission: CheckedContinuation<Bool, Never>?
    private var waiter: CheckedContinuation<Void, Never>?

    func requestAccess() async -> Bool {
        requests += 1
        if !delaysPermission { return permissionResult }
        return await withCheckedContinuation { continuation in
            permission = continuation
            waiter?.resume()
            waiter = nil
        }
    }

    func waitForRequest() async {
        if permission != nil { return }
        await withCheckedContinuation { waiter = $0 }
    }

    func completePermission(_ allowed: Bool) {
        permission?.resume(returning: allowed)
        permission = nil
    }
}

private actor DeferredReader: ReceiptTextRecognizing {
    private var pending: [UInt8: CheckedContinuation<[String], Error>] = [:]
    private var waiters: [UInt8: CheckedContinuation<Void, Never>] = [:]
    private var cancellations: Set<UInt8> = []
    private var cancellationWaiters: [UInt8: CheckedContinuation<Void, Never>] = [:]

    func recognize(_ photo: ReceiptScanPhoto) async throws -> [String] {
        let id = photo.data.first ?? 0
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                pending[id] = continuation
                waiters.removeValue(forKey: id)?.resume()
            }
        } onCancel: {
            Task { await self.recordCancellation(id) }
        }
    }

    func waitForRequest(_ id: UInt8) async {
        if pending[id] != nil { return }
        await withCheckedContinuation { waiters[id] = $0 }
    }

    func finish(_ id: UInt8, lines: [String]) { pending.removeValue(forKey: id)?.resume(returning: lines) }

    func fail(_ id: UInt8) { pending.removeValue(forKey: id)?.resume(throwing: FailedReader.Failure()) }

    func waitForCancellation(_ id: UInt8) async {
        if cancellations.remove(id) != nil { return }
        await withCheckedContinuation { cancellationWaiters[id] = $0 }
    }

    private func recordCancellation(_ id: UInt8) {
        if let waiter = cancellationWaiters.removeValue(forKey: id) {
            waiter.resume()
        } else {
            cancellations.insert(id)
        }
    }
}
