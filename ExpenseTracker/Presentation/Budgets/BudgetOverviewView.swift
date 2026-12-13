//
//  BudgetOverviewView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct BudgetOverviewView: View {
    @Bindable var model: LedgerViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showingEditor = false
    @State private var confirmingCopy = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 22) {
                        MonthHeader(model: model)
                        overallSummary
                    }.padding(.vertical, 12)
                }.listRowBackground(Color.clear).listRowSeparator(.hidden)
                Section {
                    ForEach(ExpenseCategory.allCases) { category in
                        NavigationLink {
                            BudgetCategoryExpensesView(model: model, category: category)
                        } label: {
                            CategoryBudgetProgressView(
                                progress: CategoryBudgetRules.progress(
                                    for: category, expenses: model.monthExpenses,
                                    limit: model.categoryBudgets[category]),
                                money: model.money)
                        }.accessibilityIdentifier("budgetCategory-\(category.rawValue)")
                    }
                } header: {
                    Text("Category guides")
                } footer: {
                    Text(
                        "Tap a category to see the purchases behind its total. Your monthly spending counts each purchase once."
                    )
                }
                Section {
                    Button("Copy last month’s limits", systemImage: "doc.on.doc") {
                        if model.budget != nil || !model.categoryBudgets.isEmpty {
                            confirmingCopy = true
                        } else {
                            Task { _ = await model.copyPreviousMonthBudget() }
                        }
                    }.disabled(model.isSaving).accessibilityIdentifier("copyPreviousMonthBudget")
                }
                if let error = model.error {
                    Section { Text(error).font(.footnote).foregroundStyle(.red) }
                }
            }
            .scrollContentBackground(.hidden).background(LedgerTheme.cream)
            .navigationTitle("Budgets").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Edit limits") { showingEditor = true }.accessibilityIdentifier("editBudgetLimits")
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $showingEditor) { BudgetEditorView(model: model) }
            .confirmationDialog(
                "Replace this month’s limits with last month’s?", isPresented: $confirmingCopy,
                titleVisibility: .visible
            ) {
                Button("Replace limits") { Task { _ = await model.copyPreviousMonthBudget() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Only the selected month changes. Your expenses stay as they are.")
            }
        }
    }

    private var overallSummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("MONTHLY SPENDING").font(.caption2.weight(.semibold)).tracking(1.5)
                .foregroundStyle(.secondary)
            Text(model.money(model.total)).font(.system(.largeTitle, design: .serif, weight: .medium))
                .monospacedDigit()
            if let budget = model.budget {
                ProgressView(value: min(Double(model.total) / Double(budget), 1)).tint(LedgerTheme.copper)
                    .accessibilityLabel("Overall budget used")
                    .accessibilityValue("\(model.money(model.total)) of \(model.money(budget))")
                Text(
                    model.total > budget
                        ? "\(model.money(model.total - budget)) over the \(model.money(budget)) limit"
                        : "\(model.money(budget - model.total)) remaining of \(model.money(budget))"
                ).font(.subheadline.weight(.medium))
            } else {
                Text("No overall limit. Add one, or start with a few category guides.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }.foregroundStyle(LedgerTheme.accent)
    }
}

private struct CategoryBudgetProgressView: View {
    let progress: CategoryBudgetProgress
    let money: (Int) -> String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if dynamicTypeSize.isAccessibilitySize {
                categoryLabel
                Text(money(progress.spentCents)).font(.headline).monospacedDigit()
            } else {
                HStack {
                    categoryLabel
                    Spacer()
                    Text(money(progress.spentCents)).font(.subheadline.weight(.semibold)).monospacedDigit()
                }
            }
            if
                let fraction = progress.fractionUsed,
                let remaining = progress.remainingCents,
                let limit = progress.limitCents
            {
                ProgressView(value: fraction).tint(
                    progress.isOverBudget ? LedgerTheme.copper : progress.category.color
                )
                .accessibilityHidden(true)
                Text(
                    remaining < 0
                        ? "\(money(-remaining)) over · \(money(limit)) limit"
                        : "\(money(remaining)) remaining · \(money(limit)) limit"
                ).font(.caption).foregroundStyle(progress.isOverBudget ? LedgerTheme.copper : .secondary)
            } else {
                Text("No limit set").font(.caption).foregroundStyle(.secondary)
            }
        }.padding(.vertical, 8).accessibilityElement(children: .combine)
    }

    private var categoryLabel: some View {
        Label(progress.category.title, systemImage: progress.category.symbol)
            .font(.subheadline.weight(.medium)).foregroundStyle(progress.category.color)
    }
}

private struct BudgetCategoryExpensesView: View {
    @Bindable var model: LedgerViewModel
    let category: ExpenseCategory
    @State private var editing: Expense?
    private var expenses: [Expense] { model.monthExpenses.filter { $0.category == category } }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text(model.month.formatted(.dateTime.month(.wide).year())).font(.subheadline)
                        .foregroundStyle(.secondary)
                    CategoryBudgetProgressView(
                        progress: CategoryBudgetRules.progress(
                            for: category, expenses: model.monthExpenses,
                            limit: model.categoryBudgets[category]),
                        money: model.money)
                }
            }
            Section("Contributing purchases") {
                if expenses.isEmpty {
                    Text("Nothing recorded in \(category.title.lowercased()) this month.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(expenses) { expense in
                    Button {
                        editing = expense
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            ExpenseRow(expense: expense, model: model)
                            Text(expense.date.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }.buttonStyle(.plain)
                }
            }
        }
        .scrollContentBackground(.hidden).background(LedgerTheme.cream)
        .navigationTitle(category.title).navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { expense in
            ExpenseEditorView(model: model, expense: expense) { editing = nil }
        }
    }
}
