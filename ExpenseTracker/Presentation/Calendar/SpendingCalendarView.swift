//
//  SpendingCalendarView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct SpendingCalendarView: View {
    @Bindable var model: LedgerViewModel
    var onExpenseSaved: () -> Void = {}
    @State private var dateTimeZone = TimeZone.current
    @State private var selectedDate = Calendar.current.startOfDay(for: .now)
    @State private var agenda = false
    @State private var showingBills = false
    @State private var pendingEdit: Expense?
    @State private var editing: Expense?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)
    private var calendar: Calendar { .current }
    private var selectedExpenses: [Expense] {
        model.monthExpenses.filter { calendar.isDate($0.date, inSameDayAs: selectedDate) }
    }
    private var selectedPlans: [Expense] {
        model.plannedMonthExpenses.filter { calendar.isDate($0.date, inSameDayAs: selectedDate) }
    }
    private var selectedBills: [RecurringBill] {
        model.bills.filter { !$0.isPaused && calendar.isDate($0.nextDueDate, inSameDayAs: selectedDate) }
    }
    private var monthStart: Date {
        calendar.dateInterval(of: .month, for: model.month)?.start ?? model.month
    }
    private var leadingDays: Int {
        (calendar.component(.weekday, from: monthStart) - calendar.firstWeekday + 7) % 7
    }
    private var weekdays: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let offset = calendar.firstWeekday - 1
        return Array(symbols[offset...] + symbols[..<offset])
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                MonthHeader(model: model)
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Spent this month").font(.caption).foregroundStyle(.secondary)
                        Text(model.money(model.total)).font(.system(.title, design: .serif))
                    }
                } else {
                    HStack(alignment: .firstTextBaseline) {
                        Text(model.money(model.total)).font(.system(.title, design: .serif))
                        Spacer()
                        Text("spent this month").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Choose a day").font(.headline).fixedSize(horizontal: false, vertical: true)
                        DatePicker(
                            "Choose a day", selection: $selectedDate,
                            in:
                                monthStart...(calendar.date(byAdding: .month, value: 1, to: monthStart)?
                                .addingTimeInterval(-1) ?? monthStart),
                            displayedComponents: .date
                        ).labelsHidden().datePickerStyle(.compact)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(spacing: 14) {
                        LazyVGrid(columns: columns) {
                            ForEach(Array(weekdays.enumerated()), id: \.offset) { _, day in
                                Text(day).font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(
                                    maxWidth: .infinity)
                            }
                        }
                        LazyVGrid(columns: columns, spacing: 9) {
                            ForEach(0..<leadingDays, id: \.self) { _ in Color.clear.frame(minHeight: 48) }
                            ForEach(model.dailyTotals, id: \.day) { item in
                                dayCell(item.day, cents: item.cents)
                            }
                        }
                    }.padding(16).background(
                        .background.opacity(0.65), in: RoundedRectangle(cornerRadius: 26))
                }
                HStack(spacing: 7) {
                    Circle().fill(LedgerTheme.copper).frame(width: 6, height: 6)
                    Text(
                        dynamicTypeSize.isAccessibilitySize
                            ? "Choose a day to review its expenses"
                            : "Filled dot: spent. Ring: planned expense or bill."
                    ).font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(selectedDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())).font(
                            .headline)
                        Text(model.money(selectedExpenses.reduce(0) { $0 + $1.cents })).font(.title2)
                            .fontDesign(.serif)
                    }
                    Spacer()
                    Button {
                        agenda = true
                    } label: {
                        Image(systemName: "rectangle.split.1x2").frame(width: 44, height: 44)
                    }.accessibilityLabel("Open CalendarKit day agenda")
                }
                if !selectedPlans.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Planned expenses").font(.headline)
                        ForEach(selectedPlans) { expense in
                            Button {
                                editing = expense
                            } label: {
                                ExpenseRow(expense: expense, model: model)
                            }.buttonStyle(.plain)
                        }
                        Text("These amounts enter spending on their scheduled dates.").font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if !selectedBills.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Next bills due").font(.headline)
                        ForEach(selectedBills) { bill in
                            Button {
                                showingBills = true
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Label(bill.title, systemImage: "circle.dashed").font(
                                        .subheadline.weight(.semibold))
                                    Text("\(model.money(bill.cents)) planned · not yet spending").font(
                                        .caption
                                    ).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.buttonStyle(.plain)
                        }
                    }.padding(18).background(
                        LedgerTheme.accent.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
                }
                if selectedExpenses.isEmpty {
                    Text("Nothing spent on this day. A little breathing room.").font(.subheadline)
                        .foregroundStyle(.secondary).padding(.vertical, 20)
                } else {
                    ForEach(selectedExpenses) { expense in
                        Button {
                            editing = expense
                        } label: {
                            ExpenseRow(expense: expense, model: model)
                        }.buttonStyle(.plain)
                        Divider()
                    }
                }
            }.padding(24).padding(.bottom, 24)
        }.background(LedgerTheme.cream)
            .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                let current = TimeZone.current
                selectedDate = LedgerDate.rebased(selectedDate, from: dateTimeZone, to: current)
                dateTimeZone = current
            }
            .navigationTitle("Calendar").navigationBarTitleDisplayMode(.inline)
            .onChange(of: model.monthKey) { _, _ in selectedDate = monthStart }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingBills = true
                    } label: {
                        Label("Bills", systemImage: "repeat")
                    }
                    .accessibilityIdentifier("openBills")
                }
            }
            .sheet(isPresented: $showingBills) {
                NavigationStack {
                    BillsView(model: model, onExpenseSaved: onExpenseSaved)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { showingBills = false }
                            }
                        }
                }
            }
            .sheet(
                isPresented: $agenda,
                onDismiss: {
                    editing = pendingEdit
                    pendingEdit = nil
                }
            ) {
                NavigationStack {
                    ExpenseAgendaView(
                        expenses: model.actualExpenses, date: selectedDate, currency: model.currency
                    ) {
                        pendingEdit = $0
                        agenda = false
                    }
                    .navigationTitle("Day agenda").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { agenda = false } }
                    }
                }
            }
            .sheet(item: $editing) { expense in
                ExpenseEditorView(model: model, expense: expense) { editing = nil }
            }
    }

    private func dayCell(_ date: Date, cents: Int) -> some View {
        let selected = calendar.isDate(date, inSameDayAs: selectedDate)
        let dueCount =
            model.plannedMonthExpenses.filter { calendar.isDate($0.date, inSameDayAs: date) }.count
            + model.bills.filter {
                !$0.isPaused && calendar.isDate($0.nextDueDate, inSameDayAs: date)
            }.count
        return Button {
            withAnimation(reduceMotion ? nil : .spendingDaySelection) { selectedDate = date }
        } label: {
            VStack(spacing: 6) {
                Text("\(calendar.component(.day, from: date))").font(
                    .subheadline.weight(selected ? .bold : .regular))
                HStack(spacing: 3) {
                    Circle().fill(cents > 0 ? (selected ? Color.white : LedgerTheme.copper) : .clear).frame(
                        width: 5, height: 5)
                    if dueCount > 0 {
                        Circle().stroke(selected ? Color.white : LedgerTheme.accent, lineWidth: 1).frame(
                            width: 5, height: 5)
                    }
                }
            }.frame(maxWidth: .infinity, minHeight: 48)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .background(
                    selected ? LedgerTheme.forest : LedgerTheme.copper.opacity(cents > 0 ? 0.09 : 0),
                    in: RoundedRectangle(cornerRadius: 14))
        }.buttonStyle(.plain)
            .accessibilityLabel(
                "\(date.formatted(date: .complete, time: .omitted)), \(model.money(cents)) spent, \(dueCount) planned expenses or bills due"
            )
            .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
