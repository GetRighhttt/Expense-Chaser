//
//  ExpenseAgendaView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import CalendarKit
import SwiftUI

/// Date-only expenses remain all-day entries rather than acquiring invented purchase times.
struct ExpenseAgendaView: UIViewControllerRepresentable {
    let expenses: [Expense]
    let date: Date
    let currency: String
    var onSelect: (Expense) -> Void

    func makeUIViewController(context: Context) -> ExpenseDayViewController {
        let controller = ExpenseDayViewController()
        controller.expenses = expenses
        controller.currency = currency
        controller.onSelect = onSelect
        controller.loadViewIfNeeded()
        controller.move(to: date)
        return controller
    }

    func updateUIViewController(_ controller: ExpenseDayViewController, context: Context) {
        controller.expenses = expenses
        controller.currency = currency
        controller.onSelect = onSelect
        controller.reloadData()
    }
}

final class ExpenseDayViewController: DayViewController {
    var expenses: [Expense] = []
    var currency = "USD"
    var onSelect: ((Expense) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.tintColor = UIColor(LedgerTheme.accent)
    }

    override func eventsForDate(_ date: Date) -> [EventDescriptor] {
        expenses.filter { calendar.isDate($0.date, inSameDayAs: date) }.map { expense in
            let event = Event()
            let start = calendar.startOfDay(for: expense.date)
            event.dateInterval = DateInterval(
                start: start, end: calendar.date(byAdding: .day, value: 1, to: start) ?? start)
            event.isAllDay = true
            let amount = (Decimal(expense.cents) / 100).formatted(.currency(code: currency))
            event.text = "\(expense.title) · \(amount)"
            event.color = UIColor(expense.category.color)
            event.userInfo = expense.id
            return event
        }
    }

    override func dayViewDidSelectEventView(_ eventView: EventView) {
        guard
            let id = (eventView.descriptor as? Event)?.userInfo as? UUID,
            let expense = expenses.first(where: { $0.id == id })
        else {
            return
        }
        onSelect?(expense)
    }
}
