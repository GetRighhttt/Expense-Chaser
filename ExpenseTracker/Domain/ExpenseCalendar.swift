import Foundation

struct ExpenseCalendarDraft {
    let title: String
    let date: Date
    let location: String?
}

@MainActor
protocol CalendarEventWriting {
    var canWrite: Bool { get }
    func requestAccess() async throws -> Bool
    func add(_ draft: ExpenseCalendarDraft) throws
}

@MainActor
protocol ExpenseCalendarExporting {
    /// Returns a recovery message when the expense is saved locally but calendar export fails.
    func exportNewExpense(_ expense: Expense, currency: String) -> String?
}
