//
//  InsightsView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Charts
import SwiftUI

struct InsightsView: View {
    @Bindable var model: LedgerViewModel
    @State private var insights: InsightsViewModel
    @State private var selectedDay: Date?
    @State private var transactions: InsightsTransactionSelection?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(model: LedgerViewModel) {
        self.model = model
        _insights = State(initialValue: InsightsViewModel(ledger: model))
    }

    private var chartDay: Date? {
        guard
            let selectedDay,
            let item = model.dailyTotals.first(where: {
                Calendar.current.isDate($0.day, inSameDayAs: selectedDay)
            })
        else {
            return nil
        }

        return item.day
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                MonthHeader(model: model)
                spendingChart
                if let comparison = insights.comparison {
                    comparisonCard(comparison)
                } else {
                    Text("Month-to-month comparisons will appear when this month begins.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                categoryBreakdown
                DisclosureGroup("Daily amounts") {
                    ForEach(model.dailyTotals.filter { $0.cents > 0 }, id: \.day) { item in
                        Button {
                            transactions = InsightsTransactionSelection(filter: .day(item.day))
                        } label: {
                            HStack {
                                LabeledContent(
                                    item.day.formatted(date: .abbreviated, time: .omitted),
                                    value: model.money(item.cents))
                                Image(systemName: "chevron.right").font(.caption)
                            }.font(.subheadline).padding(.vertical, 10)
                        }.buttonStyle(.plain).accessibilityHint("Show the expenses recorded on this day")
                    }
                    if model.total == 0 { Text("No spending recorded this month.").font(.subheadline) }
                }
            }.padding(24).padding(.bottom, 24)
        }.background(LedgerTheme.cream).navigationTitle("Insights").navigationBarTitleDisplayMode(.inline)
            .onChange(of: model.month) { _, _ in
                selectedDay = nil
                transactions = nil
            }
            .sheet(item: $transactions) { selection in
                InsightsTransactionsView(insights: insights, selection: selection)
            }
    }

    private var spendingChart: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(chartDay?.formatted(.dateTime.month(.abbreviated).day()) ?? "TOTAL SPENT")
                        .font(.caption.weight(.semibold)).tracking(1.4).foregroundStyle(.secondary)
                    Text(chartDay.map(insights.dayTotal) ?? model.money(model.total))
                        .font(.system(.largeTitle, design: .serif)).monospacedDigit()
                }
                Spacer()
                Image(systemName: "chart.bar.xaxis").foregroundStyle(LedgerTheme.copper).font(.title2)
            }
            Chart(model.dailyTotals, id: \.day) { item in
                BarMark(
                    x: .value("Day", item.day, unit: .day),
                    y: .value("Spent in USD", Double(item.cents) / 100)
                )
                .foregroundStyle(
                    chartDay == item.day ? LedgerTheme.copper : LedgerTheme.accent.opacity(0.75)
                ).cornerRadius(3)
                if let chartDay {
                    RuleMark(x: .value("Selected day", chartDay, unit: .day))
                        .foregroundStyle(LedgerTheme.copper.opacity(0.3))
                }
            }.frame(height: 190).chartXSelection(value: $selectedDay)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                        AxisValueLabel(format: .dateTime.day())
                        AxisTick()
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) }
                .accessibilityLabel("Daily spending in US dollars")
            if let chartDay {
                Button {
                    transactions = InsightsTransactionSelection(filter: .day(chartDay))
                } label: {
                    Label("View this day’s expenses", systemImage: "list.bullet")
                        .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                }.accessibilityIdentifier("insightsDayExpenses")
            } else {
                Text("Touch the chart to choose a day, then open its expenses.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.padding(22).background(.background.opacity(0.65), in: RoundedRectangle(cornerRadius: 26))
    }

    private var categoryBreakdown: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Where it went").font(.title2.weight(.medium)).fontDesign(.serif)
            if model.categoryTotals.isEmpty {
                Text("Your category breakdown will grow with your ledger.")
                    .foregroundStyle(.secondary).font(.subheadline)
            }
            ForEach(model.categoryTotals, id: \.category) { item in
                Button {
                    transactions = InsightsTransactionSelection(
                        filter: .category(item.category, month: model.month))
                } label: {
                    VStack(spacing: 9) {
                        HStack {
                            Label(item.category.title, systemImage: item.category.symbol)
                                .foregroundStyle(item.category.color)
                            Spacer()
                            Text(model.money(item.cents)).monospacedDigit()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }.font(.subheadline.weight(.medium))
                        GeometryReader { geometry in
                            Capsule().fill(item.category.color.opacity(0.10))
                            Capsule().fill(item.category.color).frame(
                                width: max(0, geometry.size.width) * Double(item.cents)
                                    / Double(max(model.total, 1)))
                        }.frame(height: 7).accessibilityHidden(true)
                        Text(
                            "\(Int((Double(item.cents) / Double(max(model.total, 1)) * 100).rounded()))% of spending"
                        )
                        .font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityElement(children: .combine)
                    .accessibilityHint("Show expenses in this category")
                    .accessibilityIdentifier("insightsCategory-\(item.category.rawValue)")
            }
        }
    }

    private func comparisonCard(_ comparison: InsightsComparisonPresentation) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Compared with last month", systemImage: comparisonSymbol(comparison.direction))
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 5) {
                Text(comparison.headline).font(.title2.weight(.medium)).fontDesign(.serif)
                Text(comparison.detail).font(.subheadline).foregroundStyle(.secondary)
            }
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 14) { comparisonPeriods(comparison) }
            } else {
                HStack(alignment: .top, spacing: 24) { comparisonPeriods(comparison) }
            }
            Text(comparison.scope).font(.caption).foregroundStyle(.secondary).fixedSize(
                horizontal: false, vertical: true)
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background(LedgerTheme.accent.opacity(0.06), in: RoundedRectangle(cornerRadius: 22))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("insightsComparison")
    }

    @ViewBuilder
    private func comparisonPeriods(_ comparison: InsightsComparisonPresentation) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(comparison.currentRange).font(.caption).foregroundStyle(.secondary)
            Text(comparison.currentAmount).font(.subheadline.weight(.semibold)).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading)
        VStack(alignment: .leading, spacing: 5) {
            Text(comparison.previousRange).font(.caption).foregroundStyle(.secondary)
            Text(comparison.previousAmount).font(.subheadline.weight(.semibold)).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func comparisonSymbol(_ direction: InsightsComparisonPresentation.Direction) -> String {
        switch direction {
        case .higher: "arrow.up.right"
        case .lower: "arrow.down.right"
        case .unchanged: "equal"
        case .noBaseline: "calendar"
        }
    }
}
