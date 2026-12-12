//
//  ExpenseHeaderScene.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

/// Maps the selected ledger period to one of twelve seasonal illustration assets.
///
/// Artwork follows the Gregorian month containing the selected period's anchor date in the
/// device's time zone. This keeps seasons stable when the ledger uses another calendar;
/// it does not change ledger period boundaries, dates, or spending calculations.
enum ExpenseHeaderScene: String, CaseIterable {
    case january = "ExpenseExpressJanuary"
    case february = "ExpenseExpressFebruary"
    case march = "ExpenseExpressMarch"
    case april = "ExpenseExpressApril"
    case may = "ExpenseExpressMay"
    case june = "ExpenseExpressJune"
    case july = "ExpenseExpressJuly"
    case august = "ExpenseExpressAugust"
    case september = "ExpenseExpressSeptember"
    case october = "ExpenseExpressOctober"
    case november = "ExpenseExpressNovember"
    case december = "ExpenseExpressDecember"

    /// Returns the scene for the selected date's local Gregorian month, independent of today's date.
    /// - Parameters:
    ///   - date: The selected ledger month's anchor date.
    ///   - timeZone: Zone used to interpret that date; defaults to the current device zone.
    static func scene(for date: Date, timeZone: TimeZone = .current) -> Self {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return allCases[calendar.component(.month, from: date) - 1]
    }
}
