//
//  BillsViewModel.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Observation

struct BillRowPresentation: Identifiable {
    enum Status { case overdue, dueToday, upcoming, paused }
    let bill: RecurringBill
    let amount: String
    let frequency: String
    let dueDate: String
    let status: Status
    var id: UUID { bill.id }

    var statusLabel: String {
        switch status {
        case .overdue: "Overdue"
        case .dueToday: "Due today"
        case .upcoming: "Upcoming"
        case .paused: "Paused"
        }
    }
}

struct BillHistoryPresentation: Identifiable {
    let id: String
    let title: String
    let dueDate: String
    let status: String
    let isPaid: Bool
}

@MainActor @Observable
final class BillsViewModel {
    private let ledger: LedgerViewModel
    var formError: String?

    init(ledger: LedgerViewModel) { self.ledger = ledger }

    var isSaving: Bool { ledger.isSaving }

    var actionError: String? { ledger.error }

    var calendarNotice: String? { ledger.calendarNotice }

    func clearCalendarNotice() { ledger.calendarNotice = nil }

    var activeRows: [BillRowPresentation] {
        ledger.bills.filter { !$0.isPaused }.sorted { $0.nextDueDate < $1.nextDueDate }.map(makeRow)
    }

    var pausedRows: [BillRowPresentation] {
        ledger.bills.filter(\.isPaused).sorted {
            $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }.map(makeRow)
    }

    var recentHistory: [BillHistoryPresentation] {
        ledger.billSettlements.sorted { $0.dueDate > $1.dueDate }.prefix(10).map { settlement in
            let bill = ledger.bills.first { $0.id == settlement.billID }
            return BillHistoryPresentation(
                id: settlement.id, title: bill?.title ?? "Recurring bill",
                dueDate: settlement.dueDate.formatted(date: .abbreviated, time: .omitted),
                status: settlement.expenseID == nil ? "Skipped" : "Paid", isPaid: settlement.expenseID != nil)
        }
    }

    func saveBill(
        id: UUID, title: String, amount: String, category: ExpenseCategory, frequency: BillFrequency,
        dueDate: Date
    ) async -> Bool {
        formError = nil

        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            formError = "Give this bill a name."
            return false
        }

        guard let cents = ExpenseRules.cents(from: amount) else {
            formError = "Enter a positive estimate with up to two decimal places."
            return false
        }

        let bill = RecurringBill(
            id: id, title: name, cents: cents, category: category, frequency: frequency, anchorDate: dueDate)

        guard RecurringBillRules.isValid(bill) else {
            formError = "Choose a valid due date."
            return false
        }

        return await ledger.saveBill(bill)
    }

    func markPaid(_ bill: RecurringBill, amount: String, date: Date) async -> Bool {
        formError = nil

        guard let cents = ExpenseRules.cents(from: amount) else {
            formError = "Enter a positive payment with up to two decimal places."
            return false
        }

        return await ledger.markBillPaid(bill, cents: cents, date: date)
    }

    func skip(_ bill: RecurringBill) async { _ = await ledger.skipBill(bill) }

    func pause(_ bill: RecurringBill, paused: Bool) async {
        _ = await ledger.setBillPaused(bill, isPaused: paused)
    }

    func money(_ cents: Int) -> String { ledger.money(cents) }

    func editableAmount(_ cents: Int) -> String {
        (Decimal(cents) / 100).formatted(.number.precision(.fractionLength(2)).grouping(.never))
    }

    private func makeRow(_ bill: RecurringBill) -> BillRowPresentation {
        let status: BillRowPresentation.Status
        if bill.isPaused {
            status = .paused
        } else if RecurringBillRules.isOverdue(bill) {
            status = .overdue
        } else if RecurringBillRules.isDueToday(bill) {
            status = .dueToday
        } else {
            status = .upcoming
        }

        return BillRowPresentation(
            bill: bill, amount: ledger.money(bill.cents), frequency: bill.frequency.title,
            dueDate: bill.nextDueDate.formatted(date: .abbreviated, time: .omitted), status: status)
    }
}

extension BillFrequency {
    var title: String {
        switch self {
        case .weekly: "Weekly"
        case .monthly: "Monthly"
        case .yearly: "Yearly"
        }
    }
}
