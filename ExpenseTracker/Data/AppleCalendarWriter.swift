//
//  AppleCalendarWriter.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import EventKit
import Foundation

/// Write-only access allows new events without reading the user's calendars or existing events.
@MainActor
final class AppleCalendarWriter: CalendarEventWriting {
    private let store = EKEventStore()
    var canWrite: Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        return status == .writeOnly || status == .fullAccess
    }

    func requestAccess() async throws -> Bool {
        if canWrite { return true }
        return try await store.requestWriteOnlyAccessToEvents()
    }

    func add(_ draft: ExpenseCalendarDraft) throws {
        guard canWrite else { throw CalendarWriteError.accessDenied }
        guard let calendar = store.defaultCalendarForNewEvents else { throw CalendarWriteError.noCalendar }

        let event = EKEvent(eventStore: store)
        event.calendar = calendar
        event.title = draft.title
        event.isAllDay = true
        event.startDate = Calendar.current.startOfDay(for: draft.date)
        event.endDate = Calendar.current.date(byAdding: .day, value: 1, to: event.startDate)
        event.location = draft.location
        event.notes =
            "Recorded with Expense Chaser. This is a copy; changes to the expense won’t update this event."
        try store.save(event, span: .thisEvent, commit: true)
    }
}

private enum CalendarWriteError: LocalizedError {
    case accessDenied, noCalendar
    var errorDescription: String? {
        switch self {
        case .accessDenied: "Calendar access is unavailable. Allow adding events in iPhone Settings."
        case .noCalendar:
            "No calendar is available for new events. Set up a default calendar in iPhone Settings."
        }
    }
}
