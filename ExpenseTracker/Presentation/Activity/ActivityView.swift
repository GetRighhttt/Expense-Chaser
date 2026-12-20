//
//  ActivityView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Charts
import SwiftUI

struct ActivityView: View {
    @Bindable var model: LedgerViewModel
    let add: () -> Void
    @State private var editing: Expense?
    @State private var showBudget = false
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 24) {
                    MonthHeader(model: model)
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Spent this month").font(.subheadline).foregroundStyle(.secondary)
                            Text(model.money(model.total)).font(
                                .system(.largeTitle, design: .serif, weight: .medium)
                            ).contentTransition(.numericText()).minimumScaleFactor(0.65)
                        }
                        Spacer()
                        PennyView(size: 55).rotationEffect(.degrees(-14)).padding(.bottom, 2)
                    }
                    Image(ExpenseHeaderScene.scene(for: model.month).rawValue)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 280)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                    if !model.plannedMonthExpenses.isEmpty {
                        Label(
                            "\(model.money(ExpenseRules.total(model.plannedMonthExpenses))) planned",
                            systemImage: "calendar.badge.clock"
                        ).font(.subheadline.weight(.medium)).foregroundStyle(LedgerTheme.copper)
                        Text("Planned amounts enter spending totals on their scheduled dates.").font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        showBudget = true
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(
                                    model.budget == nil && model.categoryBudgets.isEmpty
                                        ? "Give your month a little direction" : "Monthly budgets")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                            }.font(.caption.weight(.medium))
                            if let budget = model.budget {
                                ProgressView(value: min(Double(model.total) / Double(budget), 1)).tint(
                                    LedgerTheme.copper)
                                Text(
                                    model.total > budget
                                        ? "\(model.money(model.total - budget)) over budget"
                                        : "\(model.money(budget - model.total)) remaining"
                                )
                                .font(.subheadline.weight(.semibold))
                            } else {
                                Text(
                                    model.categoryBudgets.isEmpty
                                        ? "Set a budget" : "Review your category limits"
                                )
                                .font(.subheadline.weight(.semibold))
                            }
                            if !model.categoryBudgets.isEmpty {
                                Text(
                                    "\(model.categoryBudgets.count) category \(model.categoryBudgets.count == 1 ? "limit" : "limits")"
                                )
                                .font(.caption).foregroundStyle(.secondary)
                            }
                        }.foregroundStyle(LedgerTheme.accent).padding(18)
                            .background(
                                LedgerTheme.accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain).accessibilityIdentifier("openBudgets")
                    HStack {
                        Text("THE LITTLE THINGS ADD UP").font(.caption2.weight(.semibold)).tracking(1.5)
                        Spacer()
                        Text("\(model.monthEntries.count) entries").font(.caption)
                    }.foregroundStyle(.secondary)
                }.padding(.vertical, 12)
            }.listRowBackground(Color.clear).listRowSeparator(.hidden)
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        filterPill("All", category: nil)
                        ForEach(ExpenseCategory.allCases) { category in
                            filterPill(category.title, category: category)
                        }
                    }.padding(.vertical, 5)
                }
            }.listRowBackground(Color.clear).listRowSeparator(.hidden)
            if model.visibleExpenses.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label(
                            model.monthEntries.isEmpty ? "A fresh page" : "No matching expenses",
                            systemImage: "leaf")
                    } description: {
                        Text(
                            model.monthEntries.isEmpty
                                ? "Start with your next coffee, grocery run, or little treat."
                                : "Try another category or search.")
                    } actions: {
                        if model.monthEntries.isEmpty {
                            Button("Add your first expense", action: add).buttonStyle(.borderedProminent)
                        } else {
                            Button("Clear filters") {
                                model.query = ""
                                model.category = nil
                            }
                        }
                    }
                }.listRowBackground(Color.clear)
            } else {
                if !model.query.isEmpty || model.category != nil {
                    Section { LabeledContent("Filtered total", value: model.money(model.filteredTotal)) }
                        .listRowBackground(Color.clear)
                }
                ForEach(model.groupedExpenses, id: \.date) { group in
                    Section(
                        (model.isFutureDate(group.date) ? "Planned · " : "")
                            + group.date.formatted(date: .abbreviated, time: .omitted)
                    ) {
                        ForEach(group.expenses) { expense in
                            Button {
                                editing = expense
                            } label: {
                                ExpenseRow(expense: expense, model: model)
                            }
                            .swipeActions {
                                Button("Delete", role: .destructive) { Task { await model.delete(expense) } }
                                    .disabled(model.isSaving)
                            }
                        }
                    }.listRowBackground(Color.clear)
                }
            }
            if model.lastDeleted != nil {
                Section {
                    Button("Expense deleted · Undo", systemImage: "arrow.uturn.backward") {
                        Task { await model.undoDelete() }
                    }.disabled(model.isSaving)
                }
            }
            if let error = model.error { Section { Text(error).foregroundStyle(.red).font(.footnote) } }
            Color.clear.frame(height: 65).listRowBackground(Color.clear).listRowSeparator(.hidden)
        }
        .listStyle(.plain).scrollContentBackground(.hidden).background(LedgerTheme.cream)
        .navigationTitle("Activity").navigationBarTitleDisplayMode(.inline)
        .searchable(text: $model.query, prompt: "Find an expense")
        .sheet(item: $editing) { expense in
            ExpenseEditorView(model: model, expense: expense) { editing = nil }
        }
        .sheet(isPresented: $showBudget) { BudgetOverviewView(model: model) }
    }

    private func filterPill(_ title: String, category: ExpenseCategory?) -> some View {
        Button {
            model.category = category
        } label: {
            Text(title).font(.caption.weight(.semibold)).padding(.horizontal, 16).padding(.vertical, 12)
                .foregroundStyle(model.category == category ? LedgerTheme.cream : LedgerTheme.accent)
                .background(
                    model.category == category ? LedgerTheme.accent : LedgerTheme.accent.opacity(0.06),
                    in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(model.category == category ? [.isSelected] : [])
    }
}
