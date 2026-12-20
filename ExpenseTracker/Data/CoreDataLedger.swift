//
//  CoreDataLedger.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import CoreData
import Foundation

/// All managed-object access is performed on this context's private queue; callers receive domain values.
final class CoreDataLedger {
    private let context: NSManagedObjectContext
    private let readOnly: Bool

    /// Attaches the versioned SQLite store to a private-queue context.
    ///
    /// Writable stores create their parent directory. Supported schema changes use lightweight
    /// migration; iOS files remain protected until the first unlock after device restart.
    /// - Parameters:
    ///   - url: SQLite store location. Core Data manages its companion files.
    ///   - readOnly: Disallows writes and requires an existing readable store.
    /// - Throws: Directory creation, store attachment, or migration errors.
    init(url: URL, readOnly: Bool) throws {
        self.readOnly = readOnly
        if !readOnly {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        }
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: LedgerCoreDataModel.version1())
        var options: [AnyHashable: Any] = [
            NSMigratePersistentStoresAutomaticallyOption: true,
            NSInferMappingModelAutomaticallyOption: true,
            NSReadOnlyPersistentStoreOption: readOnly,
        ]
        #if os(iOS)
            options[NSPersistentStoreFileProtectionKey] =
                FileProtectionType.completeUntilFirstUserAuthentication.rawValue
        #endif
        _ = try coordinator.addPersistentStore(type: .sqlite, at: url, options: options)

        context = NSManagedObjectContext(concurrencyType: .privateQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        context.mergePolicy = NSErrorMergePolicy
        context.undoManager = nil
    }

    /// Whether the first ledger transaction committed its initialization marker.
    /// - Throws: A Core Data fetch error if the marker cannot be read.
    var isInitialized: Bool {
        get throws {
            try context.performAndWait {
                let request = NSFetchRequest<NSManagedObject>(entityName: "LedgerMetadata")
                request.predicate = NSPredicate(format: "key == %@", "initialized")
                return try context.count(for: request) == 1
            }
        }
    }

    /// Maps stored records into a validated domain snapshot on the context queue.
    ///
    /// Record order is preserved. Civil dates use the current device time zone, and historical
    /// settlement expense IDs remain valid even when the associated expense has been deleted.
    /// - Returns: Domain values with no managed objects escaping the data layer.
    /// - Throws: Fetch errors or a corrupt-data error for invalid records or relationships.
    func load() throws -> LedgerSnapshot {
        try context.performAndWait {
            let timeZone = TimeZone.current
            var snapshot = LedgerSnapshot(timeZone: timeZone)
            snapshot.expenses = try loadExpenses(timeZone: timeZone)
            try loadBudgets(into: &snapshot)
            snapshot.bills = try loadBills(timeZone: timeZone)
            snapshot.billSettlements = try loadSettlements(timeZone: timeZone)
            snapshot.claims = try loadClaims(timeZone: timeZone)

            try validate(snapshot)
            return snapshot
        }
    }

    /// Upserts the complete snapshot, removes omitted records, and commits once.
    ///
    /// Validation precedes mutation. Expenses, budgets, bills, settlements, and the first-run
    /// marker share one transaction; a failed mutation or save rolls back pending changes.
    /// - Parameter snapshot: Complete ledger state, with civil dates interpreted in its time zone.
    /// - Throws: A permission error for read-only stores, invalid-data errors, or save errors.
    func save(_ snapshot: LedgerSnapshot) throws {
        guard !readOnly else { throw CocoaError(.fileWriteNoPermission) }

        try validate(snapshot)
        try context.performAndWait {
            do {
                try updateExpenses(snapshot)
                try updateBudgets(snapshot)
                let bills = try updateBills(snapshot)
                try updateSettlements(snapshot, bills: bills)
                try updateClaims(snapshot)

                if try !isInitialized {
                    let marker = NSEntityDescription.insertNewObject(
                        forEntityName: "LedgerMetadata", into: context)
                    marker.setValue("initialized", forKey: "key")
                    marker.setValue("1", forKey: "value")
                }

                // One SQLite transaction includes expenses, limits, schedules, settlements and the import marker.
                if context.hasChanges { try context.save() }
            } catch {
                context.rollback()
                throw error
            }
        }
    }

    /// Versioned payload shares the existing metadata schema and the ledger's atomic transaction.
    /// Keeping the original Core Data model lets existing installations open without a schema migration.
    private struct ClaimsArchive: Codable {
        var version = 1
        var timeZone: TimeZone
        var claims: [ReimbursementClaim]
    }

    private func loadClaims(timeZone: TimeZone) throws -> [ReimbursementClaim] {
        let records = try fetch("LedgerMetadata").filter { $0.value(forKey: "key") as? String == "claims.v1" }
        guard records.count <= 1 else { throw corrupt() }
        guard let record = records.first else { return [] }

        let text: String = try record.required("value")
        guard let data = Data(base64Encoded: text) else { throw corrupt() }

        let archive = try JSONDecoder().decode(ClaimsArchive.self, from: data)
        guard archive.version == 1 else { throw corrupt() }

        return archive.claims.map { claim in
            var claim = claim

            func rebase(_ date: Date) -> Date {
                LedgerDate.rebased(date, from: archive.timeZone, to: timeZone)
            }
            claim.date = rebase(claim.date)
            claim.dueDate = claim.dueDate.map(rebase)
            claim.requestedDate = claim.requestedDate.map(rebase)
            claim.repayments = claim.repayments.map { payment in
                var payment = payment
                payment.date = rebase(payment.date)
                return payment
            }
            return claim
        }
    }

    private func updateClaims(_ snapshot: LedgerSnapshot) throws {
        let data = try JSONEncoder().encode(
            ClaimsArchive(timeZone: snapshot.timeZone, claims: snapshot.claims))
        let existing = try fetch("LedgerMetadata").first { $0.value(forKey: "key") as? String == "claims.v1" }
        let object = existing ?? insert("LedgerMetadata")
        object.setValue("claims.v1", forKey: "key")
        object.setValue(data.base64EncodedString(), forKey: "value")
    }

    /// Maps expense records on the context queue, preserving order and validating optional places.
    private func loadExpenses(timeZone: TimeZone) throws -> [Expense] {
        return try fetch("LedgerExpense", ordered: true).map { object in
            guard let category = ExpenseCategory(rawValue: try object.required("category")) else {
                throw corrupt()
            }

            var place: ExpensePlace?
            if let name = object.value(forKey: "placeName") as? String {
                let latitude = try object.number("latitude").doubleValue
                let longitude = try object.number("longitude").doubleValue
                guard
                    latitude.isFinite,
                    longitude.isFinite,
                    (-90...90).contains(latitude),
                    (-180...180).contains(longitude)
                else {
                    throw corrupt()
                }
                place = ExpensePlace(name: name, latitude: latitude, longitude: longitude)
            }
            return Expense(
                id: try object.required("id"), title: try object.required("title"),
                cents: try object.number("cents").intValue,
                date: try readDay("day", from: object, timeZone: timeZone), category: category,
                place: place)
        }
    }

    /// Fills overall and category limits without allowing managed objects to leave the context queue.
    private func loadBudgets(into snapshot: inout LedgerSnapshot) throws {
        for object in try fetch("LedgerBudget") {
            let month: String = try object.required("month")
            let cents = try object.number("cents").intValue
            if let name = object.value(forKey: "category") as? String {
                guard let category = ExpenseCategory(rawValue: name) else { throw corrupt() }
                snapshot.categoryBudgetLimits[month, default: [:]][category] = cents
            } else {
                snapshot.budgets[month] = cents
            }
        }
    }

    /// Restores ordered schedules and interprets their civil dates in the snapshot's time zone.
    private func loadBills(timeZone: TimeZone) throws -> [RecurringBill] {
        return try fetch("LedgerBill", ordered: true).map { object in
            guard
                let category = ExpenseCategory(rawValue: try object.required("category")),
                let frequency = BillFrequency(rawValue: try object.required("frequency"))
            else {
                throw corrupt()
            }

            var calendar = Calendar.current
            calendar.timeZone = timeZone
            return RecurringBill(
                id: try object.required("id"), title: try object.required("title"),
                cents: try object.number("cents").intValue, category: category, frequency: frequency,
                anchorDate: try readDay("anchor", from: object, timeZone: timeZone),
                nextDueDate: try readDay("due", from: object, timeZone: timeZone),
                isPaused: try object.number("paused").boolValue, calendar: calendar)
        }
    }

    /// Restores occurrence history on the context queue, requiring a retained bill relationship.
    private func loadSettlements(timeZone: TimeZone) throws -> [BillSettlement] {
        return try fetch("LedgerSettlement", ordered: true).map { object in
            guard let bill = object.value(forKey: "bill") as? NSManagedObject else { throw corrupt() }

            return BillSettlement(
                id: try object.required("id"), billID: try bill.required("id"),
                dueDate: try readDay("due", from: object, timeZone: timeZone),
                expenseID: object.value(forKey: "expenseID") as? UUID)
        }
    }

    /// Reconciles expense IDs, order, optional places, and civil dates without saving the context.
    private func updateExpenses(_ snapshot: LedgerSnapshot) throws {
        var existing = try objects("LedgerExpense", key: "id", as: UUID.self)
        for (order, expense) in snapshot.expenses.enumerated() {
            let object = existing.removeValue(forKey: expense.id) ?? insert("LedgerExpense")
            object.setValue(expense.id, forKey: "id")
            object.setValue(expense.title, forKey: "title")
            object.setValue(Int64(expense.cents), forKey: "cents")
            object.setValue(expense.category.rawValue, forKey: "category")
            object.setValue(Int64(order), forKey: "order")
            setDay(expense.date, prefix: "day", on: object, timeZone: snapshot.timeZone)
            object.setValue(expense.place?.name, forKey: "placeName")
            object.setValue(expense.place?.latitude, forKey: "latitude")
            object.setValue(expense.place?.longitude, forKey: "longitude")
        }
        existing.values.forEach(context.delete)
    }

    /// Reconciles overall and category limits using distinct keys within each month.
    private func updateBudgets(_ snapshot: LedgerSnapshot) throws {
        var existing = try objects("LedgerBudget", key: "key", as: String.self)

        func save(_ cents: Int, month: String, category: ExpenseCategory?) {
            let key = category.map { "category:\(month):\($0.rawValue)" } ?? "overall:\(month)"
            let object = existing.removeValue(forKey: key) ?? insert("LedgerBudget")
            object.setValue(key, forKey: "key")
            object.setValue(month, forKey: "month")
            object.setValue(category?.rawValue, forKey: "category")
            object.setValue(Int64(cents), forKey: "cents")
        }
        for (month, cents) in snapshot.budgets { save(cents, month: month, category: nil) }
        for (month, limits) in snapshot.categoryBudgetLimits {
            for (category, cents) in limits { save(cents, month: month, category: category) }
        }
        existing.values.forEach(context.delete)
    }

    /// Reconciles schedules and returns their managed objects for settlement relationships.
    private func updateBills(_ snapshot: LedgerSnapshot) throws -> [UUID: NSManagedObject] {
        var existing = try objects("LedgerBill", key: "id", as: UUID.self)
        var result: [UUID: NSManagedObject] = [:]
        for (order, bill) in snapshot.bills.enumerated() {
            let object = existing.removeValue(forKey: bill.id) ?? insert("LedgerBill")
            object.setValue(bill.id, forKey: "id")
            object.setValue(bill.title, forKey: "title")
            object.setValue(Int64(bill.cents), forKey: "cents")
            object.setValue(bill.category.rawValue, forKey: "category")
            object.setValue(bill.frequency.rawValue, forKey: "frequency")
            object.setValue(bill.isPaused, forKey: "paused")
            object.setValue(Int64(order), forKey: "order")
            setDay(bill.anchorDate, prefix: "anchor", on: object, timeZone: snapshot.timeZone)
            setDay(bill.nextDueDate, prefix: "due", on: object, timeZone: snapshot.timeZone)
            result[bill.id] = object
        }
        existing.values.forEach(context.delete)
        return result
    }

    /// Reconciles occurrence history, requiring each settlement to reference a retained bill.
    private func updateSettlements(_ snapshot: LedgerSnapshot, bills: [UUID: NSManagedObject]) throws {
        var existing = try objects("LedgerSettlement", key: "id", as: String.self)
        for (order, settlement) in snapshot.billSettlements.enumerated() {
            guard let bill = bills[settlement.billID] else { throw corrupt() }

            let object = existing.removeValue(forKey: settlement.id) ?? insert("LedgerSettlement")
            object.setValue(settlement.id, forKey: "id")
            object.setValue(settlement.expenseID, forKey: "expenseID")
            object.setValue(bill, forKey: "bill")
            object.setValue(Int64(order), forKey: "order")
            setDay(settlement.dueDate, prefix: "due", on: object, timeZone: snapshot.timeZone)
        }
        existing.values.forEach(context.delete)
    }

    /// Fetches an entity on the context queue, optionally restoring snapshot order.
    private func fetch(_ entity: String, ordered: Bool = false) throws -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        if ordered { request.sortDescriptors = [NSSortDescriptor(key: "order", ascending: true)] }
        return try context.fetch(request)
    }

    /// Indexes fetched objects by a required unique key; duplicate or missing keys are corrupt data.
    private func objects<Key: Hashable>(_ entity: String, key: String, as type: Key.Type) throws -> [Key:
        NSManagedObject]
    {
        var result: [Key: NSManagedObject] = [:]
        for object in try fetch(entity) {
            let identifier: Key = try object.required(key)
            guard result.updateValue(object, forKey: identifier) == nil else { throw corrupt() }
        }
        return result
    }

    /// Inserts a pending record on the context queue; the caller owns transaction completion.
    private func insert(_ entity: String) -> NSManagedObject {
        NSEntityDescription.insertNewObject(forEntityName: entity, into: context)
    }

    /// Stores a date as Gregorian components interpreted in the snapshot time zone.
    private func setDay(_ date: Date, prefix: String, on object: NSManagedObject, timeZone: TimeZone) {
        let day = CivilDay(date, timeZone: timeZone)
        object.setValue(day.year, forKey: prefix + "Year")
        object.setValue(day.month, forKey: prefix + "Month")
        object.setValue(day.day, forKey: prefix + "Day")
    }

    /// Reconstructs a civil date in the requested zone, rejecting invalid date components.
    private func readDay(_ prefix: String, from object: NSManagedObject, timeZone: TimeZone) throws -> Date {
        let day = CivilDay(
            year: try object.number(prefix + "Year").intValue,
            month: try object.number(prefix + "Month").intValue,
            day: try object.number(prefix + "Day").intValue)
        guard let date = day.date(in: timeZone) else { throw corrupt() }

        return date
    }

    /// Rejects invalid domain values, duplicate IDs, orphan settlements, and invalid coordinates.
    private func validate(_ snapshot: LedgerSnapshot) throws {
        guard
            snapshot.claims.allSatisfy(ReimbursementRules.isValid),
            Set(snapshot.claims.map(\.id)).count == snapshot.claims.count,
            snapshot.expenses.allSatisfy(ExpenseRules.isValid),
            snapshot.bills.allSatisfy(RecurringBillRules.isValid),
            Set(snapshot.expenses.map(\.id)).count == snapshot.expenses.count,
            Set(snapshot.bills.map(\.id)).count == snapshot.bills.count,
            Set(snapshot.billSettlements.map(\.id)).count == snapshot.billSettlements.count,
            snapshot.budgets.values.allSatisfy({ $0 > 0 && $0 <= ExpenseRules.maximumCents }),
            snapshot.categoryBudgetLimits.values.allSatisfy({
                CategoryBudgetRules.areValid(overall: nil, categories: $0)
            }),
            snapshot.billSettlements.allSatisfy({ settlement in
                snapshot.bills.contains { $0.id == settlement.billID }
            })
        else {
            throw corrupt()
        }

        for expense in snapshot.expenses {
            if let place = expense.place {
                guard
                    place.latitude.isFinite,
                    place.longitude.isFinite,
                    (-90...90).contains(place.latitude),
                    (-180...180).contains(place.longitude)
                else {
                    throw corrupt()
                }
            }
        }
    }

    /// Supplies the common decoding error for inconsistent persisted records.
    private func corrupt() -> CocoaError { CocoaError(.coderReadCorrupt) }
}

extension NSManagedObject {
    /// Reads a required typed attribute or reports corrupt storage. Call on the context queue.
    fileprivate func required<Value>(_ key: String) throws -> Value {
        guard let value = value(forKey: key) as? Value else { throw CocoaError(.coderReadCorrupt) }

        return value
    }

    /// Reads a required numeric attribute without coercing missing values to zero.
    fileprivate func number(_ key: String) throws -> NSNumber { try required(key) }
}
