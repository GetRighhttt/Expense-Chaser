//
//  LedgerViewModel.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation
import Observation

@MainActor @Observable
final class LedgerViewModel {
    enum Phase { case loading, ready, failed }
    private(set) var phase: Phase = .loading
    private(set) var expenses: [Expense] = []
    private(set) var claims: [ReimbursementClaim] = []
    private(set) var budgets: [String: Int] = [:]
    private(set) var categoryBudgetLimits: [String: [ExpenseCategory: Int]] = [:]
    private(set) var bills: [RecurringBill] = []
    private(set) var billSettlements: [BillSettlement] = []
    private(set) var isSaving = false
    private(set) var lastDeleted: Expense?
    var error: String?
    var calendarNotice: String?
    var month: Date
    private(set) var referenceDate: Date
    private let now: () -> Date
    var query = ""
    var category: ExpenseCategory?
    let currency = "USD"
    private var dateTimeZone = TimeZone.current
    private var timeZoneRefreshPending = false
    private let store: ExpenseStore
    private let calendarExport: (any ExpenseCalendarExporting)?

    init(
        store: ExpenseStore = ExpenseStore(), calendarExport: (any ExpenseCalendarExporting)? = nil,
        now: @escaping () -> Date = { .now }
    ) {
        self.now = now
        let today = Calendar.current.startOfDay(for: now())
        referenceDate = today
        month = today
        self.store = store
        self.calendarExport = calendarExport
    }
    var actualExpenses: [Expense] { ExpenseRules.actual(expenses, asOf: referenceDate) }
    var monthEntries: [Expense] { ExpenseRules.inMonth(expenses, month: month).sorted { $0.date > $1.date } }
    var monthExpenses: [Expense] { ExpenseRules.actual(monthEntries, asOf: referenceDate) }
    var plannedMonthExpenses: [Expense] { monthEntries.filter { isPlanned($0) } }
    func isPlanned(_ expense: Expense) -> Bool { ExpenseRules.isPlanned(expense, asOf: referenceDate) }
    func isFutureDate(_ date: Date) -> Bool {
        Calendar.current.compare(date, to: referenceDate, toGranularity: .day) == .orderedDescending
    }
    var availableMonths: [Date] {
        LedgerMonths.available(
            expenses: expenses, bills: bills,
            budgetKeys: Array(Set(budgets.keys).union(categoryBudgetLimits.keys)), today: referenceDate)
    }
    var previousMonth: Date? {
        let start = Calendar.current.dateInterval(of: .month, for: month)?.start ?? month
        return availableMonths.last { $0 < start }
    }
    var nextMonth: Date? {
        let start = Calendar.current.dateInterval(of: .month, for: month)?.start ?? month
        return availableMonths.first { $0 > start }
    }
    func goToPreviousMonth() { if let previousMonth { month = previousMonth } }
    func goToNextMonth() { if let nextMonth { month = nextMonth } }
    func refreshDate() {
        let current = Calendar.current.startOfDay(for: now())
        if !Calendar.current.isDate(current, equalTo: referenceDate, toGranularity: .month),
            Calendar.current.isDate(month, equalTo: referenceDate, toGranularity: .month)
        {
            month = current
        }
        referenceDate = current
    }
    var visibleExpenses: [Expense] {
        monthEntries.filter { expense in
            (category == nil || expense.category == category)
                && (query.isEmpty || expense.title.localizedCaseInsensitiveContains(query)
                    || expense.place?.name.localizedCaseInsensitiveContains(query) == true)
        }
    }
    var total: Int { ExpenseRules.total(monthExpenses) }
    var filteredTotal: Int { ExpenseRules.total(ExpenseRules.actual(visibleExpenses, asOf: referenceDate)) }
    var monthKey: String { ExpenseRules.monthKey(month) }
    var budget: Int? { budgets[monthKey] }
    var categoryBudgets: [ExpenseCategory: Int] { categoryBudgetLimits[monthKey] ?? [:] }
    var groupedExpenses: [(date: Date, expenses: [Expense])] {
        Dictionary(grouping: visibleExpenses) { Calendar.current.startOfDay(for: $0.date) }
            .sorted { $0.key > $1.key }.map { ($0.key, $0.value) }
    }
    var categoryTotals: [(category: ExpenseCategory, cents: Int)] {
        ExpenseRules.categoryTotals(monthExpenses)
    }
    var dailyTotals: [(day: Date, cents: Int)] { ExpenseRules.dailyTotals(monthExpenses, month: month) }
    func load() async {
        guard phase != .ready else { return }
        phase = .loading
        do {
            let snapshot = try await store.load()
            guard !Task.isCancelled else { return }
            dateTimeZone = snapshot.timeZone
            expenses = snapshot.expenses
            claims = snapshot.claims
            budgets = snapshot.budgets
            categoryBudgetLimits = snapshot.categoryBudgetLimits
            bills = snapshot.bills
            billSettlements = snapshot.billSettlements
            phase = .ready
            error = nil
        } catch {
            phase = .failed
            self.error =
                "Your ledger couldn’t be opened. Your saved file has been left untouched. Please try again."
        }
    }
    func save(_ expense: Expense, exportToCalendar: Bool = true) async -> Bool {
        guard
            phase == .ready,
            !isSaving,
            ExpenseRules.isValid(expense)
        else {
            return false
        }
        let isNew = !expenses.contains { $0.id == expense.id }
        var next = expenses
        if let index = next.firstIndex(where: { $0.id == expense.id }) {
            next[index] = expense
        } else {
            next.append(expense)
        }
        guard await persist(expenses: next, budgets: budgets) else { return false }
        if isNew && isPlanned(expense) {
            month = Calendar.current.dateInterval(of: .month, for: expense.date)?.start ?? expense.date
        }
        if isNew && exportToCalendar {
            calendarNotice = calendarExport?.exportNewExpense(expense, currency: currency)
        }
        return true
    }
    func delete(_ expense: Expense) async {
        if await persist(expenses: expenses.filter { $0.id != expense.id }, budgets: budgets) {
            lastDeleted = expense
        }
    }
    func undoDelete() async {
        guard let expense = lastDeleted else { return }
        if await save(expense, exportToCalendar: false) { lastDeleted = nil }
    }
    func setBudget(_ cents: Int) async -> Bool {
        guard cents > 0, cents <= ExpenseRules.maximumCents else { return false }
        var next = budgets
        next[monthKey] = cents
        return await persist(expenses: expenses, budgets: next)
    }
    func setMonthlyBudget(overall: Int?, categories: [ExpenseCategory: Int]) async -> Bool {
        guard CategoryBudgetRules.areValid(overall: overall, categories: categories) else {
            error = "Enter positive budget limits with up to two decimal places."
            return false
        }
        let key = monthKey
        var nextBudgets = budgets
        nextBudgets[key] = overall
        var nextCategories = categoryBudgetLimits
        nextCategories[key] = categories.isEmpty ? nil : categories
        return await persist(expenses: expenses, budgets: nextBudgets, categoryBudgetLimits: nextCategories)
    }

    func copyPreviousMonthBudget() async -> Bool {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .month, for: month)?.start ?? month
        guard let previous = calendar.date(byAdding: .month, value: -1, to: start) else { return false }
        let key = ExpenseRules.monthKey(previous)
        let overall = budgets[key]
        let categories = categoryBudgetLimits[key] ?? [:]
        guard overall != nil || !categories.isEmpty else {
            error = "There aren’t any limits to copy from the previous month."
            return false
        }
        return await setMonthlyBudget(overall: overall, categories: categories)
    }

    func saveBill(_ bill: RecurringBill) async -> Bool {
        guard RecurringBillRules.isValid(bill) else {
            error = "Check the bill’s name, amount and schedule."
            return false
        }
        var next = bills
        if let index = next.firstIndex(where: { $0.id == bill.id }) {
            next[index] = bill
        } else {
            next.append(bill)
        }
        return await persist(expenses: expenses, budgets: budgets, bills: next)
    }

    func markBillPaid(_ bill: RecurringBill, cents: Int, date: Date) async -> Bool {
        guard
            let index = unsettledBillIndex(bill),
            let nextDate = RecurringBillRules.nextDueDate(for: bill)
        else {
            return false
        }
        let paymentDate = Calendar.current.startOfDay(for: date)
        let expense = Expense(title: bill.title, cents: cents, date: paymentDate, category: bill.category)
        guard ExpenseRules.isValid(expense), paymentDate <= Calendar.current.startOfDay(for: .now) else {
            error = "Enter a valid paid amount and a payment date no later than today."
            return false
        }
        var nextBills = bills
        nextBills[index].nextDueDate = nextDate
        let settlement = BillSettlement(
            id: bill.occurrenceID, billID: bill.id, dueDate: bill.nextDueDate, expenseID: expense.id)
        guard
            await persist(
                expenses: expenses + [expense], budgets: budgets, bills: nextBills,
                billSettlements: billSettlements + [settlement])
        else {
            return false
        }
        calendarNotice = calendarExport?.exportNewExpense(expense, currency: currency)
        return true
    }

    func skipBill(_ bill: RecurringBill) async -> Bool {
        guard
            let index = unsettledBillIndex(bill),
            let nextDate = RecurringBillRules.nextDueDate(for: bill)
        else {
            return false
        }
        var nextBills = bills
        nextBills[index].nextDueDate = nextDate
        let settlement = BillSettlement(id: bill.occurrenceID, billID: bill.id, dueDate: bill.nextDueDate)
        return await persist(
            expenses: expenses, budgets: budgets, bills: nextBills,
            billSettlements: billSettlements + [settlement])
    }

    func setBillPaused(_ bill: RecurringBill, isPaused: Bool) async -> Bool {
        guard let index = bills.firstIndex(where: { $0.id == bill.id }), bills[index] == bill else {
            error = "This bill has changed. Please reopen it and try again."
            return false
        }
        var next = bills
        next[index].isPaused = isPaused
        return await persist(expenses: expenses, budgets: budgets, bills: next)
    }

    private func unsettledBillIndex(_ bill: RecurringBill) -> Int? {
        guard phase == .ready, !isSaving else { return nil }
        guard
            let index = bills.firstIndex(where: { $0.id == bill.id }),
            bills[index] == bill,
            !bill.isPaused,
            !billSettlements.contains(where: { $0.id == bill.occurrenceID })
        else {
            error = "This bill has already changed or is paused. Reopen it before recording a payment."
            return nil
        }
        return index
    }

    /// Saves a claim without changing the purchase it may reference.
    func saveClaim(_ claim: ReimbursementClaim) async -> Bool {
        guard ReimbursementRules.isValid(claim),
            Calendar.current.startOfDay(for: claim.date) <= referenceDate,
            claim.repayments.allSatisfy({
                Calendar.current.startOfDay(for: $0.date) >= Calendar.current.startOfDay(for: claim.date)
            })
        else {
            error = "Check the name, person, amount and repayment history."
            return false
        }
        var next = claims
        if let index = next.firstIndex(where: { $0.id == claim.id }) {
            guard next[index].repayments == claim.repayments else {
                error = "The repayments changed. Reopen this claim before editing."
                return false
            }
            next[index] = claim
        } else {
            next.append(claim)
        }
        return await persist(expenses: expenses, budgets: budgets, claims: next)
    }

    /// Deletes a claim and its repayment history together; linked purchases remain intact.
    func deleteClaim(_ claim: ReimbursementClaim) async -> Bool {
        guard claims.contains(claim) else { return false }
        guard await persist(expenses: expenses, budgets: budgets, claims: claims.filter { $0.id != claim.id })
        else { return false }
        #if os(iOS)
            if let filename = claim.receiptFilename { ClaimReceiptStore.remove(filename) }
        #endif
        return true
    }

    /// Applies a positive repayment against the latest outstanding balance.
    func recordRepayment(claimID: UUID, cents: Int, date: Date) async -> Bool {
        guard let index = claims.firstIndex(where: { $0.id == claimID }) else { return false }
        guard cents > 0, cents <= claims[index].remainingCents,
            date.timeIntervalSinceReferenceDate.isFinite,
            Calendar.current.startOfDay(for: date) <= referenceDate,
            Calendar.current.startOfDay(for: date) >= Calendar.current.startOfDay(for: claims[index].date)
        else {
            error = "Enter a repayment up to the remaining balance, dated no later than today."
            return false
        }
        var next = claims
        next[index].repayments.append(
            ClaimRepayment(cents: cents, date: Calendar.current.startOfDay(for: date)))
        return await persist(expenses: expenses, budgets: budgets, claims: next)
    }

    /// Corrects a recorded repayment and restores its amount to the outstanding balance.
    func removeRepayment(claimID: UUID, repaymentID: UUID) async -> Bool {
        guard let index = claims.firstIndex(where: { $0.id == claimID }),
            claims[index].repayments.contains(where: { $0.id == repaymentID })
        else { return false }
        var next = claims
        next[index].repayments.removeAll { $0.id == repaymentID }
        return await persist(expenses: expenses, budgets: budgets, claims: next)
    }

    func shiftMonth(_ offset: Int) {
        let start = Calendar.current.dateInterval(of: .month, for: month)?.start ?? month
        if let date = Calendar.current.date(byAdding: .month, value: offset, to: start) { month = date }
    }
    private func persist(
        expenses next: [Expense], budgets nextBudgets: [String: Int],
        categoryBudgetLimits nextCategoryLimits: [String: [ExpenseCategory: Int]]? = nil,
        bills nextBills: [RecurringBill]? = nil, billSettlements nextSettlements: [BillSettlement]? = nil,
        claims nextClaims: [ReimbursementClaim]? = nil
    ) async -> Bool {
        guard phase == .ready, !isSaving else { return false }
        isSaving = true
        defer {
            isSaving = false
            if timeZoneRefreshPending {
                timeZoneRefreshPending = false
                synchronizeTimeZone()
            }
        }
        let snapshot = LedgerSnapshot(
            expenses: next, budgets: nextBudgets,
            categoryBudgetLimits: nextCategoryLimits ?? categoryBudgetLimits,
            bills: nextBills ?? bills, billSettlements: nextSettlements ?? billSettlements,
            claims: nextClaims ?? claims, timeZone: dateTimeZone
        )
        do {
            try await store.save(snapshot)
            expenses = snapshot.expenses
            claims = snapshot.claims
            budgets = snapshot.budgets
            categoryBudgetLimits = snapshot.categoryBudgetLimits
            bills = snapshot.bills
            billSettlements = snapshot.billSettlements
            error = nil
            return true
        } catch {
            self.error = "That change couldn’t be saved. Please try again."
            return false
        }
    }
    func synchronizeTimeZone() {
        let current = TimeZone.current
        guard dateTimeZone != current else { return }
        guard !isSaving else {
            timeZoneRefreshPending = true
            return
        }
        let previous = dateTimeZone
        func rebase(_ date: Date) -> Date { LedgerDate.rebased(date, from: previous, to: current) }
        expenses = expenses.map { expense in
            var value = expense
            value.date = rebase(expense.date)
            return value
        }
        bills = bills.map { bill in
            var value = bill
            value.anchorDate = rebase(bill.anchorDate)
            value.nextDueDate = rebase(bill.nextDueDate)
            return value
        }
        billSettlements = billSettlements.map {
            BillSettlement(id: $0.id, billID: $0.billID, dueDate: rebase($0.dueDate), expenseID: $0.expenseID)
        }
        if let deleted = lastDeleted {
            var value = deleted
            value.date = rebase(deleted.date)
            lastDeleted = value
        }
        claims = claims.map { claim in
            var value = claim
            value.date = rebase(value.date)
            value.dueDate = value.dueDate.map(rebase)
            value.requestedDate = value.requestedDate.map(rebase)
            value.repayments = value.repayments.map { repayment in
                var result = repayment
                result.date = rebase(result.date)
                return result
            }
            return value
        }
        month = rebase(month)
        dateTimeZone = current
    }

    func money(_ cents: Int) -> String {
        (Decimal(cents) / 100).formatted(.currency(code: currency))
    }
}
