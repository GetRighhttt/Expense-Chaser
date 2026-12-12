//
//  BudgetEditorView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct BudgetEditorView: View {
    let model: LedgerViewModel
    @State private var editor: BudgetEditorViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: String?

    init(model: LedgerViewModel) {
        self.model = model
        _editor = State(initialValue: BudgetEditorViewModel(model: model))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Monthly limit in USD", text: $editor.overallAmount)
                        .keyboardType(.decimalPad).focused($focusedField, equals: "overall")
                        .accessibilityIdentifier("overallBudgetAmount")
                } header: {
                    Text("Overall month · USD")
                } footer: {
                    Text(
                        "Leave a field blank to remove its limit. You can keep recording expenses after reaching a budget."
                    )
                }
                Section {
                    ForEach(ExpenseCategory.allCases) { category in
                        VStack(alignment: .leading, spacing: 9) {
                            Label(category.title, systemImage: category.symbol)
                                .foregroundStyle(category.color).font(.subheadline.weight(.medium))
                            TextField("No limit", text: categoryBinding(category))
                                .keyboardType(.decimalPad).focused($focusedField, equals: category.rawValue)
                                .accessibilityLabel("\(category.title) budget in US dollars")
                                .accessibilityIdentifier("categoryBudget-\(category.rawValue)")
                        }.padding(.vertical, 5)
                    }
                } header: {
                    Text("Category limits · USD")
                } footer: {
                    Text(
                        "Category limits are separate guides within your monthly spending. They are never added to your actual spending total."
                    )
                }
                if let validation = editor.validation {
                    Section { Text(validation).font(.footnote).foregroundStyle(.red) }
                }
                if let error = model.error {
                    Section { Text(error).font(.footnote).foregroundStyle(.red) }
                }
                Section {
                    Button(model.isSaving ? "Saving limits…" : "Save budgets") {
                        focusedField = nil
                        Task { if await editor.save() { dismiss() } }
                    }.disabled(model.isSaving).accessibilityIdentifier("saveBudgets")
                }
            }
            .navigationTitle("Edit limits").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(model.isSaving)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focusedField = nil }
                }
            }
            .interactiveDismissDisabled(model.isSaving)
        }
    }

    private func categoryBinding(_ category: ExpenseCategory) -> Binding<String> {
        Binding(
            get: { editor.categoryAmounts[category, default: ""] },
            set: { editor.categoryAmounts[category] = $0 })
    }
}
