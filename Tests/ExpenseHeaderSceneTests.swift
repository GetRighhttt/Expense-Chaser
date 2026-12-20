//
//  ExpenseHeaderSceneTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Testing

@testable import ExpenseCore

struct ExpenseHeaderSceneTests {
    @Test func everyMonthHasOneDistinctNamedScene() throws {
        let zone = try #require(TimeZone(secondsFromGMT: 0))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let names = [
            "January", "February", "March", "April", "May", "June", "July", "August",
            "September", "October", "November", "December",
        ]
        let assets = try (1...12).map { month in
            let date = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: 1)))
            let scene = ExpenseHeaderScene.scene(for: date, timeZone: zone)
            #expect(scene.rawValue == "ExpenseExpress" + names[month - 1])
            return scene
        }
        #expect(Set(assets).count == 12)
    }

    @Test func sceneChangesWithSelectedMonthAcrossYearBoundary() throws {
        var calendar = Calendar(identifier: .gregorian)
        let zone = try #require(TimeZone(secondsFromGMT: 0))
        calendar.timeZone = zone
        let december = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 1)))
        let january = try #require(calendar.date(byAdding: .month, value: 1, to: december))

        #expect(ExpenseHeaderScene.scene(for: december, timeZone: zone) == .december)
        #expect(ExpenseHeaderScene.scene(for: january, timeZone: zone) == .january)
    }

    @Test func monthBoundaryUsesDeviceZoneRatherThanUTCTimestamp() throws {
        let utc = try #require(TimeZone(secondsFromGMT: 0))
        let west = try #require(TimeZone(secondsFromGMT: -8 * 3600))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let boundary = try #require(
            calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 2)))

        #expect(ExpenseHeaderScene.scene(for: boundary, timeZone: utc) == .january)
        #expect(ExpenseHeaderScene.scene(for: boundary, timeZone: west) == .december)
    }
}
