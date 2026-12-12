import XCTest

final class ExpenseTrackerUITests: XCTestCase {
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
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
