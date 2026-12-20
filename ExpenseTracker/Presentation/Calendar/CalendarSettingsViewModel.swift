//
//  CalendarSettingsViewModel.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Observation

@MainActor @Observable
final class CalendarSettingsViewModel: ExpenseCalendarExporting {
    private(set) var isEnabled: Bool
    private(set) var isRequesting = false
    var message: String?
    private let preferences: UserDefaults
    private let writer: any CalendarEventWriting
    private let key = "saveNewExpensesToAppleCalendar"

    init(preferences: UserDefaults, writer: any CalendarEventWriting) {
        self.preferences = preferences
        self.writer = writer
        isEnabled = preferences.bool(forKey: key)
    }

    func setEnabled(_ enabled: Bool) async {
        guard !isRequesting else { return }

        message = nil
        guard enabled else {
            updatePreference(false)
            return
        }

        isRequesting = true
        defer { isRequesting = false }

        do {
            let granted = try await writer.requestAccess()
            updatePreference(granted)
            if !granted {
                message = "Calendar access wasn’t allowed. You can enable adding events in iPhone Settings."
            }
        } catch {
            updatePreference(false)
            message = "Calendar access couldn’t be enabled. Please try again."
        }
    }

    func refreshAuthorization() {
        if isEnabled && !writer.canWrite {
            updatePreference(false)
            message = "Calendar access is off. Enable it again to add future expenses."
        }
    }

    func exportNewExpense(_ expense: Expense, currency: String) -> String? {
        guard isEnabled else { return nil }
        guard writer.canWrite else {
            refreshAuthorization()
            return "Your expense is saved. It wasn’t added to Apple Calendar because calendar access is off."
        }

        let amount = (Decimal(expense.cents) / 100).formatted(.currency(code: currency))
        let draft = ExpenseCalendarDraft(
            title: "\(expense.title) · \(amount)", date: expense.date, location: expense.place?.name)

        do {
            try writer.add(draft)
            return nil
        } catch {
            return
                "Your expense is saved, but it couldn’t be added to Apple Calendar. \(error.localizedDescription)"
        }
    }

    private func updatePreference(_ enabled: Bool) {
        isEnabled = enabled
        preferences.set(enabled, forKey: key)
    }
}
