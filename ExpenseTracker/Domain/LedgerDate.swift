//
//  LedgerDate.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

/// Keeps a date-only value on the same civil day when the device changes time zone.
enum LedgerDate {
    static func rebased(_ date: Date, from source: TimeZone, to destination: TimeZone) -> Date {
        var sourceCalendar = Calendar(identifier: .gregorian)
        sourceCalendar.timeZone = source
        var destinationCalendar = Calendar(identifier: .gregorian)
        destinationCalendar.timeZone = destination
        let parts = sourceCalendar.dateComponents([.year, .month, .day], from: date)
        return destinationCalendar.date(from: parts) ?? date
    }
}
