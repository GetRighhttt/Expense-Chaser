//
//  ExpenseStore.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

/// A complete ledger transaction expressed as domain values, independent of Core Data.
///
/// Civil dates are interpreted in `timeZone` when saving. Loading reconstructs them in the
/// device's current time zone. Budget dictionaries use `ExpenseRules.monthKey` period keys.
struct LedgerSnapshot {
    var expenses: [Expense] = []
    var budgets: [String: Int] = [:]
    var categoryBudgetLimits: [String: [ExpenseCategory: Int]] = [:]
    var bills: [RecurringBill] = []
    var billSettlements: [BillSettlement] = []
    var claims: [ReimbursementClaim] = []
    var timeZone: TimeZone = .current
}

/// Serializes ledger transactions while managed objects stay on Core Data's private queue.
actor ExpenseStore {
    private let url: URL
    private let legacyURL: URL
    private let readOnly: Bool
    private var database: CoreDataLedger?

    /// Configures a lazily opened SQLite ledger and its optional legacy import source.
    ///
    /// - Parameters:
    ///   - url: SQLite store location, including its filename.
    ///   - legacyURL: JSON import source; defaults to the SQLite filename with a `.json` extension.
    ///   - readOnly: Opens an initialized store without permitting writes or first-run import.
    init(
        url: URL = URL.applicationSupportDirectory.appending(path: "ExpenseTracker/ledger.sqlite"),
        legacyURL: URL? = nil, readOnly: Bool = false
    ) {
        self.url = url
        self.legacyURL = legacyURL ?? url.deletingPathExtension().appendingPathExtension("json")
        self.readOnly = readOnly
    }

    /// Opens the ledger, imports legacy records if needed, and returns its committed state.
    ///
    /// - Throws: Store-opening, legacy-decoding, initialization, or record-validation errors.
    ///   Invalid legacy data is retained and prevents initialization as an empty ledger.
    func load() throws -> LedgerSnapshot { try open().load() }

    /// Replaces the committed ledger with a validated snapshot in one transaction.
    ///
    /// Opens and initializes the store before saving. A failure preserves the previously
    /// committed state and is propagated to the caller before UI state is published.
    /// - Parameter snapshot: The complete desired ledger, including unchanged records.
    /// - Throws: Initialization, validation, read-only, or Core Data save errors.
    func save(_ snapshot: LedgerSnapshot) throws { try open().save(snapshot) }

    /// Caches the database only after records and the initialization marker commit together.
    /// The legacy JSON remains untouched; an initialized database never imports it again.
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
