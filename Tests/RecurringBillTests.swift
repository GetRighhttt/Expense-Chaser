//
//  RecurringBillTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Testing

@testable import ExpenseCore

struct RecurringBillTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    @Test func monthlyThirtyFirstReturnsAfterFebruary() throws {
        let january = try date(2027, 1, 31)
        var bill = RecurringBill(
            title: "Rent", cents: 150_000, category: .home, frequency: .monthly, anchorDate: january,
            calendar: calendar)
        bill.nextDueDate = try #require(RecurringBillRules.nextDueDate(for: bill, calendar: calendar))
        #expect(bill.nextDueDate == (try date(2027, 2, 28)))
        bill.nextDueDate = try #require(RecurringBillRules.nextDueDate(for: bill, calendar: calendar))
        #expect(bill.nextDueDate == (try date(2027, 3, 31)))
    }

    @Test func yearlyLeapDayClampsThenReturnsInLeapYear() throws {
        let leapDay = try date(2024, 2, 29)
        var bill = RecurringBill(
            title: "Membership", cents: 9_900, category: .leisure, frequency: .yearly, anchorDate: leapDay,
            calendar: calendar)
        for year in 2025...2027 {
            bill.nextDueDate = try #require(RecurringBillRules.nextDueDate(for: bill, calendar: calendar))
            #expect(bill.nextDueDate == (try date(year, 2, 28)))
        }
        bill.nextDueDate = try #require(RecurringBillRules.nextDueDate(for: bill, calendar: calendar))
        #expect(bill.nextDueDate == (try date(2028, 2, 29)))
    }

    @Test func weeklyScheduleCrossesYearBoundaryWithoutSkipping() throws {
        let due = try date(2026, 12, 28)
        let bill = RecurringBill(
            title: "Travel pass", cents: 2_500, category: .transport, frequency: .weekly, anchorDate: due,
            calendar: calendar)
        #expect(RecurringBillRules.nextDueDate(for: bill, calendar: calendar) == (try date(2027, 1, 4)))
    }

    @Test func occurrenceIdentityIsStableUntilScheduleAdvances() throws {
        var bill = RecurringBill(
            title: "Internet", cents: 6_000, category: .home, frequency: .monthly,
            anchorDate: try date(2026, 12, 12), calendar: calendar)
        let original = bill.occurrenceID
        bill.cents = 6_500
        bill.isPaused = true
        #expect(bill.occurrenceID == original)
        bill.nextDueDate = try #require(RecurringBillRules.nextDueDate(for: bill, calendar: calendar))
        #expect(bill.occurrenceID != original)
    }

    @Test func pausedAndTodayBillsAreNotOverdue() throws {
        let today = try date(2026, 12, 12)
        var bill = RecurringBill(
            title: "Internet", cents: 6_000, category: .home, frequency: .monthly, anchorDate: today,
            calendar: calendar)
        #expect(RecurringBillRules.isDueToday(bill, today: today, calendar: calendar))
        #expect(!RecurringBillRules.isOverdue(bill, today: today, calendar: calendar))
        let tomorrow = try date(2026, 12, 13)

        #expect(RecurringBillRules.isOverdue(bill, today: tomorrow, calendar: calendar))
        bill.isPaused = true
        #expect(!RecurringBillRules.isOverdue(bill, today: tomorrow, calendar: calendar))
    }

    @Test func invalidBillsCannotAdvance() throws {
        var bill = RecurringBill(
            title: "", cents: 0, category: .other, frequency: .monthly, anchorDate: try date(2026, 12, 1),
            calendar: calendar)
        #expect(!RecurringBillRules.isValid(bill))
        #expect(RecurringBillRules.nextDueDate(for: bill, calendar: calendar) == nil)
        bill.title = "Rent"
        bill.cents = 100
        bill.nextDueDate = try date(2026, 11, 1)
        #expect(!RecurringBillRules.isValid(bill))
    }
}
