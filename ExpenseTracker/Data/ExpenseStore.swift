import Foundation

struct LedgerSnapshot {
    var expenses: [Expense] = []
    var budgets: [String: Int] = [:]
    var categoryBudgetLimits: [String: [ExpenseCategory: Int]] = [:]
    var bills: [RecurringBill] = []
    var billSettlements: [BillSettlement] = []
    var timeZone: TimeZone = .current
}

/// Serializes ledger transactions while managed objects stay on Core Data's private queue.
actor ExpenseStore {
    private let url: URL
    private let legacyURL: URL
    private let readOnly: Bool
    private var database: CoreDataLedger?

    init(
        url: URL = URL.applicationSupportDirectory.appending(path: "ExpenseTracker/ledger.sqlite"),
        legacyURL: URL? = nil, readOnly: Bool = false
    ) {
        self.url = url
        self.legacyURL = legacyURL ?? url.deletingPathExtension().appendingPathExtension("json")
        self.readOnly = readOnly
    }

    func load() throws -> LedgerSnapshot { try open().load() }

    func save(_ snapshot: LedgerSnapshot) throws { try open().save(snapshot) }

    private func open() throws -> CoreDataLedger {
        if let database { return database }
        let database = try CoreDataLedger(url: url, readOnly: readOnly)
        if try !database.isInitialized {
            let snapshot =
                FileManager.default.fileExists(atPath: legacyURL.path)
                ? try LegacyLedgerReader.load(from: legacyURL) : LedgerSnapshot()
            // Records and the import marker commit together. The source JSON remains available for recovery.
            try database.save(snapshot)
        }
        self.database = database
        return database
    }
}
