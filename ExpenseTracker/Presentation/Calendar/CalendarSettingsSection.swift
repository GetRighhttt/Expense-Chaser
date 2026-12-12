//
//  CalendarSettingsSection.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct CalendarSettingsSection: View {
    @Bindable var model: CalendarSettingsViewModel
    var body: some View {
        Section {
            Toggle(
                "Save new expenses to Apple Calendar",
                isOn: Binding(
                    get: { model.isEnabled },
                    set: { enabled in Task { await model.setEnabled(enabled) } }
                )
            ).disabled(model.isRequesting).accessibilityIdentifier("appleCalendarToggle")
            if model.isRequesting { ProgressView("Requesting Calendar access…") }
            if let message = model.message {
                Text(message).font(.footnote).foregroundStyle(.secondary)
                Button("Open iPhone Settings") {
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    UIApplication.shared.open(url)
                }
            }
        } header: {
            Label("Apple Calendar", systemImage: "calendar.badge.plus")
        } footer: {
            Text(
                "Off by default. When enabled, new expenses are added as all-day events to your default calendar. Calendar copies stay as they are if you edit or delete an expense here. Turning this off stops future copies."
            )
        }
        .onAppear { model.refreshAuthorization() }
    }
}
