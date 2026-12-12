//
//  InsightsTransactionsView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct InsightsTransactionsView: View {
    let insights: InsightsViewModel
    let selection: InsightsTransactionSelection
    @Environment(\.dismiss) private var dismiss
    @State private var editing: Expense?
    private var expenses: [Expense] { insights.transactions(for: selection) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(insights.subtitle(for: selection)).font(.subheadline).foregroundStyle(.secondary)
                        Text(insights.ledger.money(ExpenseRules.total(expenses)))
                            .font(.system(.largeTitle, design: .serif)).monospacedDigit()
                        Text("\(expenses.count) \(expenses.count == 1 ? "expense" : "expenses")")
                            .font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical, 10)
                }.listRowBackground(Color.clear)
                if expenses.isEmpty {
                    ContentUnavailableView(
                        "No matching expenses", systemImage: "list.bullet.rectangle",
                        description: Text("Changes to your ledger are reflected here too.")
                    )
                    .listRowBackground(Color.clear)
                }
                ForEach(expenses) { expense in
                    Button {
                        editing = expense
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            ExpenseRow(expense: expense, model: insights.ledger)
                            Text(expense.date.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }.buttonStyle(.plain).listRowBackground(Color.clear)
                }
            }.listStyle(.plain).scrollContentBackground(.hidden).background(LedgerTheme.cream)
                .navigationTitle(insights.title(for: selection)).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
                .sheet(item: $editing) { expense in
                    ExpenseEditorView(model: insights.ledger, expense: expense) { editing = nil }
                }
        }
    }
}
