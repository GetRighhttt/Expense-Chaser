//
//  CategoryBudgetTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Testing

@testable import ExpenseCore

struct CategoryBudgetTests {
    @Test func categoryLimitsDoNotAddToActualSpending() {
        let expenses = [
            Expense(title: "Coffee", cents: 500, date: .now, category: .food),
            Expense(title: "Groceries", cents: 2500, date: .now, category: .food),
            Expense(title: "Bus", cents: 300, date: .now, category: .transport),
        ]
        let food = CategoryBudgetRules.progress(for: .food, expenses: expenses, limit: 10_000)
        let transport = CategoryBudgetRules.progress(for: .transport, expenses: expenses, limit: 2000)

        #expect(food.spentCents == 3000)
        #expect(food.remainingCents == 7000)
        #expect(food.fractionUsed == 0.3)
        #expect(transport.spentCents == 300)
        #expect(ExpenseRules.total(expenses) == 3300)
        #expect(food.spentCents + transport.spentCents == 3300)
    }

    @Test func overBudgetPreservesExactExcessAndCapsTheProgressBar() {
        let expense = Expense(title: "Dinner", cents: 12_000, date: .now, category: .food)
        let progress = CategoryBudgetRules.progress(for: .food, expenses: [expense], limit: 10_000)

        #expect(progress.remainingCents == -2000)
        #expect(progress.isOverBudget)
        #expect(progress.fractionUsed == 1)
    }

    @Test func missingLimitsStayUnsetAndInvalidLimitsAreRejected() {
        let progress = CategoryBudgetRules.progress(for: .home, expenses: [], limit: nil)

        #expect(progress.limitCents == nil)
        #expect(progress.remainingCents == nil)
        #expect(progress.fractionUsed == nil)
        #expect(!progress.isOverBudget)
        #expect(CategoryBudgetRules.areValid(overall: nil, categories: [:]))
        #expect(CategoryBudgetRules.areValid(overall: nil, categories: [.food: 100]))
        #expect(!CategoryBudgetRules.areValid(overall: 0, categories: [:]))
        #expect(!CategoryBudgetRules.areValid(overall: nil, categories: [.food: -1]))
        #expect(
            !CategoryBudgetRules.areValid(overall: nil, categories: [.food: ExpenseRules.maximumCents + 1]))
    }

    @Test func categoryProgressUsesOnlyTheSelectedMonthsExpenses() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let december = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31)))
        let january = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        let expenses = [
            Expense(title: "December", cents: 500, date: december, category: .food),
            Expense(title: "January", cents: 700, date: january, category: .food),
        ]
        let progress = CategoryBudgetRules.progress(
            for: .food, expenses: ExpenseRules.inMonth(expenses, month: december, calendar: calendar),
            limit: 1000)
        #expect(progress.spentCents == 500)
        #expect(progress.remainingCents == 500)
    }
}
