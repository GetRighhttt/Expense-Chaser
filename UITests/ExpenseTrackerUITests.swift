//
//  ExpenseTrackerUITests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import XCTest

final class ExpenseTrackerUITests: XCTestCase {
    /// Exercises the normal Release app without test-only storage or seeded data.
    /// Adds one clearly named review purchase and confirms that it survives relaunch.
    @MainActor
    func testReleaseReviewerWalkthrough() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        if app.buttons["Skip"].waitForExistence(timeout: 8) { app.buttons["Skip"].tap() }
        XCTAssertTrue(app.buttons["Add expense"].waitForExistence(timeout: 12))
        capture("release-launch")
        app.buttons["Add expense"].tap()
        app.textFields["expenseAmount"].tap()
        app.textFields["expenseAmount"].typeText("4.99")
        app.textFields["expenseTitle"].tap()
        app.textFields["expenseTitle"].typeText("Review sample coffee\n")
        app.swipeUp()
        app.buttons["Save expense"].tap()
        XCTAssertTrue(app.staticTexts["Review sample coffee"].firstMatch.waitForExistence(timeout: 8))
        capture("release-saved-expense")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Review sample coffee"].firstMatch.waitForExistence(timeout: 8))
        capture("release-persisted-expense")
        app.tabBars.buttons["Calendar"].tap()
        capture("release-calendar")
        app.tabBars.buttons["Insights"].tap()
        capture("release-insights")
        app.tabBars.buttons["Places"].tap()
        capture("release-places")
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.switches["appleCalendarToggle"].waitForExistence(timeout: 5))
        capture("release-settings")
        app.buttons["Done"].tap()
        app.tabBars.buttons["Activity"].tap()
        XCTAssertTrue(app.staticTexts["Review sample coffee"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testIntroductionSaveEditRelaunchAndNavigation() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["Take a look"].waitForExistence(timeout: 15))
        capture("01-introduction")
        app.buttons["Take a look"].tap()
        capture("02-introduction-calendar")
        app.buttons["Take a look"].tap()
        app.buttons["Start tracking"].tap()
        XCTAssertTrue(app.buttons["Add expense"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Previous month"].exists)
        XCTAssertFalse(app.buttons["Next month"].exists)
        capture("03-empty-ledger")
        app.buttons["Add expense"].tap()
        let amount = app.textFields["expenseAmount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.tap()
        amount.typeText("4.99")
        capture("04-amount-entry")
        app.textFields["expenseTitle"].tap()
        app.textFields["expenseTitle"].typeText("Verification coffee\n")
        app.swipeUp()
        app.buttons["Save expense"].tap()
        XCTAssertTrue(app.staticTexts["Verification coffee"].waitForExistence(timeout: 8))
        capture("05-ledger")

        app.terminate()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Verification coffee"].waitForExistence(timeout: 8))
        app.staticTexts["Verification coffee"].tap()
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.tap()
        amount.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "5.99")
        app.buttons["Done"].tap()
        app.swipeUp()
        app.buttons["Save expense"].tap()
        XCTAssertTrue(app.staticTexts["$5.99"].firstMatch.waitForExistence(timeout: 8))
        app.tabBars.buttons["Calendar"].tap()
        capture("06-calendar")
        app.buttons["Open CalendarKit day agenda"].tap()
        XCTAssertTrue(app.navigationBars["Day agenda"].waitForExistence(timeout: 5))
        capture("07-calendarkit-agenda")
        app.buttons["Done"].tap()
        app.tabBars.buttons["Insights"].tap()
        capture("08-insights")
        app.tabBars.buttons["Places"].tap()
        capture("09-places-empty")
        app.buttons["Settings"].tap()
        let calendarToggle = app.switches["appleCalendarToggle"]
        XCTAssertTrue(calendarToggle.waitForExistence(timeout: 5))
        XCTAssertEqual(calendarToggle.value as? String, "0")
        capture("10-calendar-settings")
        app.buttons["Done"].tap()
    }

    @MainActor
    func testMerchantSearchAndMap() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 10))
        app.buttons["Skip"].tap()
        app.buttons["Add expense"].tap()
        app.textFields["expenseAmount"].tap()
        app.textFields["expenseAmount"].typeText("19.50")
        app.textFields["expenseTitle"].tap()
        app.textFields["expenseTitle"].typeText("Map verification\n")
        app.swipeUp()
        app.buttons["Add a place"].tap()
        XCTAssertTrue(app.navigationBars["Add a place"].waitForExistence(timeout: 5))
        let search = app.searchFields["Merchant and city"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Wynwood Walls Miami")
        let place = app.staticTexts["Wynwood Walls"].firstMatch
        XCTAssertTrue(place.waitForExistence(timeout: 20))
        capture("11-merchant-search")
        place.tap()
        XCTAssertTrue(app.buttons["Save expense"].waitForExistence(timeout: 5))
        app.buttons["Save expense"].tap()
        XCTAssertTrue(app.staticTexts["Map verification"].waitForExistence(timeout: 8))
        app.tabBars.buttons["Places"].tap()
        XCTAssertTrue(app.staticTexts["1 purchase · 1 place"].waitForExistence(timeout: 5))
        capture("12-merchant-map")
        app.buttons["Show list"].tap()
        XCTAssertTrue(app.staticTexts["Wynwood Walls"].firstMatch.waitForExistence(timeout: 5))
        capture("13-merchant-list")
    }

    @MainActor
    func testLargeTextCalendarUsesAccessibleDatePicker() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = [
            "--ui-testing", "--reset-ui-testing", "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityXXXL",
        ]
        app.launch()
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 10))
        capture("14-large-text-introduction")
        app.buttons["Skip"].tap()
        app.tabBars.buttons["Calendar"].tap()
        XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 5))
        capture("15-large-text-calendar")
    }

    @MainActor
    func testRecurringPaymentCategoryBudgetAndInsightDrillDown() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 10))
        app.buttons["Skip"].tap()
        app.tabBars.buttons["Calendar"].tap()
        app.buttons["openBills"].tap()
        XCTAssertTrue(app.buttons["Add recurring bill"].waitForExistence(timeout: 5))
        app.buttons["Add recurring bill"].tap()
        app.textFields["billTitle"].tap()
        app.textFields["billTitle"].typeText("Internet verification")
        app.textFields["billAmount"].tap()
        app.textFields["billAmount"].typeText("60.00")
        app.swipeUp()
        app.buttons["Create bill"].tap()
        XCTAssertTrue(app.staticTexts["Internet verification"].firstMatch.waitForExistence(timeout: 5))
        capture("16-recurring-bill")
        app.buttons["Mark paid"].tap()
        let payment = app.textFields["billPaymentAmount"]
        XCTAssertTrue(payment.waitForExistence(timeout: 5))
        payment.tap()
        payment.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "55.00")
        app.swipeUp()
        app.buttons["Confirm payment"].tap()
        XCTAssertTrue(app.staticTexts["Recent occurrences"].waitForExistence(timeout: 8))
        capture("17-bill-paid")
        app.navigationBars["Recurring bills"].buttons["Done"].tap()
        app.tabBars.buttons["Activity"].tap()
        XCTAssertTrue(app.staticTexts["Internet verification"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["openBudgets"].tap()
        XCTAssertTrue(app.buttons["editBudgetLimits"].waitForExistence(timeout: 5))
        app.buttons["editBudgetLimits"].tap()
        app.textFields["overallBudgetAmount"].tap()
        app.textFields["overallBudgetAmount"].typeText("500")
        app.textFields["categoryBudget-home"].tap()
        app.textFields["categoryBudget-home"].typeText("50")
        app.swipeUp()
        app.swipeUp()
        app.buttons["saveBudgets"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "$5.00 over"))
                .firstMatch.waitForExistence(timeout: 5))
        capture("18-category-budgets")
        app.navigationBars["Budgets"].buttons["Done"].tap()
        app.tabBars.buttons["Insights"].tap()
        app.swipeUp()
        app.swipeUp()
        XCTAssertTrue(app.buttons["insightsCategory-home"].waitForExistence(timeout: 5))
        app.buttons["insightsCategory-home"].tap()
        XCTAssertTrue(app.staticTexts["Internet verification"].firstMatch.waitForExistence(timeout: 5))
        capture("19-insights-drilldown")
        app.terminate()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Internet verification"].firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor
    func testReadmeGallery() async throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-testing", "--readme-gallery"]
        app.launchEnvironment["EXPENSE_GALLERY_LEDGER"] = try galleryLedger()
        app.launch()
        XCTAssertTrue(app.staticTexts["Morning coffee"].firstMatch.waitForExistence(timeout: 12))
        capture("readme-activity")

        app.tabBars.buttons["Calendar"].tap()
        XCTAssertTrue(app.buttons["openBills"].waitForExistence(timeout: 5))
        capture("readme-calendar")
        app.buttons["openBills"].tap()
        XCTAssertTrue(app.staticTexts["Music subscription"].firstMatch.waitForExistence(timeout: 5))
        capture("readme-bills")
        app.navigationBars["Recurring bills"].buttons["Done"].tap()

        app.tabBars.buttons["Insights"].tap()
        XCTAssertTrue(
            app.otherElements["insightsComparison"].waitForExistence(timeout: 3)
                || app.staticTexts["No previous spending"].exists
                || app.staticTexts["Compared with last month"].exists)
        capture("readme-insights")

        app.tabBars.buttons["Activity"].tap()
        app.buttons["openBudgets"].tap()
        XCTAssertTrue(app.buttons["editBudgetLimits"].waitForExistence(timeout: 5))
        capture("readme-budgets")
        app.navigationBars["Budgets"].buttons["Done"].tap()

        app.tabBars.buttons["Places"].tap()
        XCTAssertTrue(app.buttons["Fit all purchases"].waitForExistence(timeout: 8))
        try await Task.sleep(for: .seconds(2))
        capture("readme-places")

        app.buttons["Add expense"].tap()
        let amount = app.textFields["expenseAmount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.tap()
        amount.typeText("24.50")
        app.textFields["expenseTitle"].tap()
        app.textFields["expenseTitle"].typeText("Groceries\n")
        capture("readme-add-expense")
        app.navigationBars["New expense"].buttons["Cancel"].tap()

        app.buttons["Settings"].tap()
        XCTAssertTrue(app.switches["appleCalendarToggle"].waitForExistence(timeout: 5))
        capture("readme-settings")
        app.buttons["Replay introduction"].tap()
        XCTAssertTrue(app.buttons["Take a look"].waitForExistence(timeout: 5))
        capture("readme-introduction")
    }

    private func galleryLedger() throws -> String {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date.now
        let start = try XCTUnwrap(calendar.dateInterval(of: .month, for: now)?.start)
        let previous = try XCTUnwrap(calendar.date(byAdding: .month, value: -1, to: start))
        func day(_ number: Int, month: Date? = nil) -> [String: Int] {
            let parts = calendar.dateComponents([.year, .month], from: month ?? start)
            return ["year": parts.year ?? 2026, "month": parts.month ?? 12, "day": number]
        }
        func place(_ name: String, _ latitude: Double, _ longitude: Double) -> [String: Any] {
            ["name": name, "latitude": latitude, "longitude": longitude]
        }
        let cafe = place("Corner cafe", 25.8020, -80.2035)
        let walls = place("Wynwood Walls", 25.8011, -80.1994)
        let market = place("Neighborhood market", 25.7991, -80.2010)
        let dining = place("Dinner in Wynwood", 25.8070, -80.1965)
        let today = calendar.component(.day, from: now)
        func record(
            _ title: String, _ cents: Int, _ number: Int, _ category: String, location: [String: Any]? = nil,
            month: Date? = nil, id: UUID = UUID()
        ) -> [String: Any] {
            var value: [String: Any] = [
                "id": id.uuidString, "title": title, "cents": cents,
                "day": day(min(number, month == nil ? today : 28), month: month), "category": category,
            ]
            if let location { value["place"] = location }
            return value
        }
        let internetID = UUID()
        let billID = UUID()
        let expenses = [
            record("Electric bill", 14650, 1, "home"),
            record("Internet", 5500, 4, "home", id: internetID),
            record("A new book", 2850, 7, "shopping"),
            record("Museum tickets", 1950, 8, "leisure", location: walls),
            record("Museum shop", 850, 8, "leisure", location: walls),
            record("Movie night", 1650, 9, "leisure"),
            record("Weekly groceries", 8426, 10, "food", location: market),
            record("Dinner with friends", 3265, 11, "food", location: dining),
            record("Train ticket", 275, 11, "transport"),
            record("Morning coffee", 650, today, "food", location: cafe),
            record("Lunch break", 1875, today, "food", location: cafe),
            record("Parking", 400, today, "transport"),
            record("Electric bill", 15900, 1, "home", month: previous),
            record("Internet", 5500, 4, "home", month: previous),
            record("Weekly groceries", 9980, 10, "food", month: previous),
            record("Dinner with friends", 4200, 11, "food", month: previous),
            record("Coffee stop", 550, 12, "food", month: previous),
        ]
        let nextMonth = try XCTUnwrap(calendar.date(byAdding: .month, value: 1, to: start))
        let due = day(min(today + 3, 28))
        let bills: [[String: Any]] = [
            [
                "id": UUID().uuidString, "title": "Music subscription", "cents": 1099, "category": "leisure",
                "frequency": "monthly", "anchorDay": due, "nextDueDay": due, "isPaused": false,
            ],
            [
                "id": UUID().uuidString, "title": "Gym membership", "cents": 3500, "category": "leisure",
                "frequency": "monthly", "anchorDay": day(min(today + 5, 28)),
                "nextDueDay": day(min(today + 5, 28)), "isPaused": false,
            ],
            [
                "id": billID.uuidString, "title": "Internet", "cents": 5500, "category": "home",
                "frequency": "monthly", "anchorDay": day(4), "nextDueDay": day(4, month: nextMonth),
                "isPaused": false,
            ],
        ]
        let parts = calendar.dateComponents([.year, .month], from: start)
        let key = "\(parts.year ?? 0)-\(parts.month ?? 0)"
        let data: [String: Any] = [
            "version": 2, "expenses": expenses, "budgets": [key: 90000],
            "categoryBudgetLimits": [
                key: ["food": 15000, "shopping": 6000, "transport": 2000, "home": 18000, "leisure": 4000]
            ],
            "bills": bills,
            "billSettlements": [
                [
                    "id": "\(billID.uuidString):\(key)-4", "billID": billID.uuidString, "dueDay": day(4),
                    "expenseID": internetID.uuidString,
                ]
            ],
        ]
        return try XCTUnwrap(String(data: JSONSerialization.data(withJSONObject: data), encoding: .utf8))
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
