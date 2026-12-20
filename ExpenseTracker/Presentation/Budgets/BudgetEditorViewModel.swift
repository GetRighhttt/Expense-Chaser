//
//  BudgetEditorViewModel.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Observation

/// Owns the budget form, validation and atomic save action for the selected month.
@MainActor @Observable
final class BudgetEditorViewModel {
    var overallAmount: String
    var categoryAmounts: [ExpenseCategory: String]
    private(set) var validation: String?
    private let model: LedgerViewModel

    init(model: LedgerViewModel) {
        self.model = model
        overallAmount = Self.inputAmount(model.budget)
        categoryAmounts = Dictionary(
            uniqueKeysWithValues: ExpenseCategory.allCases.map { category in
                (category, Self.inputAmount(model.categoryBudgets[category]))
            })
    }

    func save() async -> Bool {
        guard !model.isSaving else { return false }

        validation = nil
        let overall: Int?
        if overallAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            overall = nil
        } else if let cents = ExpenseRules.cents(from: overallAmount) {
            overall = cents
        } else {
            validation = "Enter a positive monthly limit with up to two decimal places, or leave it blank."
            return false
        }

        var categories: [ExpenseCategory: Int] = [:]
        for category in ExpenseCategory.allCases {
            let input = categoryAmounts[category, default: ""]
            guard !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            guard let cents = ExpenseRules.cents(from: input) else {
                validation =
                    "Enter a positive \(category.title.lowercased()) limit with up to two decimal places, or leave it blank."
                return false
            }
            categories[category] = cents
        }

        guard CategoryBudgetRules.areValid(overall: overall, categories: categories) else {
            validation = "One of these limits is outside the supported amount range."
            return false
        }

        return await model.setMonthlyBudget(overall: overall, categories: categories)
    }

    private static func inputAmount(_ cents: Int?) -> String {
        guard let cents else { return "" }

        return (Decimal(cents) / 100).formatted(.number.precision(.fractionLength(2)).grouping(.never))
    }
}
