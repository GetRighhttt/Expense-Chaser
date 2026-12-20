//
//  CategoryBudget.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

/// A category limit compares actual spending without contributing to the overall spending total.
struct CategoryBudgetProgress: Equatable {
    let category: ExpenseCategory
    let spentCents: Int
    let limitCents: Int?

    var remainingCents: Int? { limitCents.map { $0 - spentCents } }
    var isOverBudget: Bool { remainingCents.map { $0 < 0 } ?? false }
    var fractionUsed: Double? {
        guard let limitCents, limitCents > 0 else { return nil }

        return min(1, max(0, Double(spentCents) / Double(limitCents)))
    }
}

enum CategoryBudgetRules {
    /// Empty limits remove a monthly plan; a missing limit never means a zero-dollar allowance.
    static func areValid(overall: Int?, categories: [ExpenseCategory: Int]) -> Bool {
        if let overall, !isValidLimit(overall) { return false }
        return categories.values.allSatisfy(isValidLimit)
    }

    static func progress(
        for category: ExpenseCategory, expenses: [Expense], limit: Int?
    ) -> CategoryBudgetProgress {
        CategoryBudgetProgress(
            category: category,
            spentCents: ExpenseRules.total(expenses.filter { $0.category == category }),
            limitCents: limit)
    }

    private static func isValidLimit(_ cents: Int) -> Bool {
        cents > 0 && cents <= ExpenseRules.maximumCents
    }
}
