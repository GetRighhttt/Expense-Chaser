//
//  ReceiptScanView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI
import UIKit

/// Reviews on-device receipt or price-tag amounts before filling the manual expense editor.
struct ReceiptScanView: View {
    let onUseAmount: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var model = ReceiptScanViewModel(
        reader: VisionReceiptReader(), camera: ReceiptCameraAccess())
    @State private var showsCamera = false
    @State private var cameraRequest: Task<Void, Never>?
    @FocusState private var editsAmount: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        editsAmount = false
                        cameraRequest?.cancel()
                        cameraRequest = Task {
                            if await model.canOpenCamera(), !Task.isCancelled { showsCamera = true }
                        }
                    } label: {
                        Label("Open Camera", systemImage: "camera")
                    }.disabled(model.phase == .reading || model.requestingCamera)
                        .accessibilityIdentifier("openReceiptCamera")
                    if model.phase == .reading { ProgressView("Reading amounts on-device…") }
                    if model.requestingCamera { ProgressView("Requesting camera access…") }
                    if let notice = model.notice { Text(notice).foregroundStyle(.secondary) }
                    if model.offersSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                        Link("Open iPhone Settings", destination: url)
                    }
                } footer: {
                    Text(
                        "Photograph a receipt or price tag. The photo is processed on this device and discarded after scanning; it isn’t saved or uploaded."
                    )
                }
                if !model.candidates.isEmpty {
                    Section("Choose an amount") {
                        ForEach(model.candidates) { candidate in
                            Button {
                                editsAmount = false
                                model.select(candidate.id)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(candidate.amount).font(.headline)
                                        Text(candidate.note).font(.subheadline)
                                        Text(candidate.context).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if model.selectedID == candidate.id {
                                        Image(systemName: "checkmark").accessibilityHidden(true)
                                    }
                                }
                            }.buttonStyle(.plain)
                                .accessibilityAddTraits(model.selectedID == candidate.id ? [.isSelected] : [])
                        }
                    }
                }
                Section {
                    TextField("Amount in USD", text: $model.amount)
                        .keyboardType(.decimalPad).focused($editsAmount)
                        .accessibilityIdentifier("scannedExpenseAmount")
                    Button("Use amount") {
                        guard let cents = model.confirmedCents else { return }
                        onUseAmount(cents)
                        model.cancel()
                        dismiss()
                    }.disabled(model.confirmedCents == nil || model.requestingCamera)
                        .accessibilityIdentifier("useScannedExpenseAmount")
                } header: {
                    Text("Confirm or edit · USD")
                } footer: {
                    Text(
                        "Check the final amount, including tax and tip. This fills the expense form; you still review its name, date, and category before saving."
                    )
                }
            }
            .scrollContentBackground(.hidden).background(LedgerTheme.cream)
            .navigationTitle("Scan receipt").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        model.cancel()
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { editsAmount = false }
                }
            }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            ReceiptCameraView { photo in
                showsCamera = false
                if let photo { model.read(photo) }
            }.ignoresSafeArea()
        }
        .onDisappear {
            cameraRequest?.cancel()
            cameraRequest = nil
            model.cancel()
        }
    }
}
