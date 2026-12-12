import CoreData
import Foundation

/// All managed-object access is performed on this context's private queue; callers receive domain values.
final class CoreDataLedger {
    private let context: NSManagedObjectContext
    private let readOnly: Bool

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

    var isInitialized: Bool {
        get throws {
            try context.performAndWait {
                let request = NSFetchRequest<NSManagedObject>(entityName: "LedgerMetadata")
                request.predicate = NSPredicate(format: "key == %@", "initialized")
                return try context.count(for: request) == 1
            }
        }
    }

    func load() throws -> LedgerSnapshot {
        try context.performAndWait {
            let timeZone = TimeZone.current
            var snapshot = LedgerSnapshot(timeZone: timeZone)
            snapshot.expenses = try fetch("LedgerExpense", ordered: true).map { object in
                guard let category = ExpenseCategory(rawValue: try object.required("category")) else {
                    throw corrupt()
                }
                var place: ExpensePlace?
                if let name = object.value(forKey: "placeName") as? String {
                    let latitude = try object.number("latitude").doubleValue
                    let longitude = try object.number("longitude").doubleValue
                    guard latitude.isFinite, longitude.isFinite, (-90...90).contains(latitude),
                        (-180...180).contains(longitude)
                    else { throw corrupt() }
                    place = ExpensePlace(name: name, latitude: latitude, longitude: longitude)
                }
                return Expense(
                    id: try object.required("id"), title: try object.required("title"),
                    cents: try object.number("cents").intValue,
                    date: try readDay("day", from: object, timeZone: timeZone), category: category,
                    place: place)
            }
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
            snapshot.bills = try fetch("LedgerBill", ordered: true).map { object in
                guard let category = ExpenseCategory(rawValue: try object.required("category")),
                    let frequency = BillFrequency(rawValue: try object.required("frequency"))
                else { throw corrupt() }
                var calendar = Calendar.current
                calendar.timeZone = timeZone
                return RecurringBill(
                    id: try object.required("id"), title: try object.required("title"),
                    cents: try object.number("cents").intValue, category: category, frequency: frequency,
                    anchorDate: try readDay("anchor", from: object, timeZone: timeZone),
                    nextDueDate: try readDay("due", from: object, timeZone: timeZone),
                    isPaused: try object.number("paused").boolValue, calendar: calendar)
            }
            snapshot.billSettlements = try fetch("LedgerSettlement", ordered: true).map { object in
                guard let bill = object.value(forKey: "bill") as? NSManagedObject else { throw corrupt() }
                return BillSettlement(
                    id: try object.required("id"), billID: try bill.required("id"),
                    dueDate: try readDay("due", from: object, timeZone: timeZone),
                    expenseID: object.value(forKey: "expenseID") as? UUID)
            }
            try validate(snapshot)
            return snapshot
        }
    }

    func save(_ snapshot: LedgerSnapshot) throws {
        guard !readOnly else { throw CocoaError(.fileWriteNoPermission) }
        try validate(snapshot)
        try context.performAndWait {
            do {
                try updateExpenses(snapshot)
                try updateBudgets(snapshot)
                let bills = try updateBills(snapshot)
                try updateSettlements(snapshot, bills: bills)
                if try fetch("LedgerMetadata").isEmpty {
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

    private func fetch(_ entity: String, ordered: Bool = false) throws -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        if ordered { request.sortDescriptors = [NSSortDescriptor(key: "order", ascending: true)] }
        return try context.fetch(request)
    }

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

    private func insert(_ entity: String) -> NSManagedObject {
        NSEntityDescription.insertNewObject(forEntityName: entity, into: context)
    }

    private func setDay(_ date: Date, prefix: String, on object: NSManagedObject, timeZone: TimeZone) {
        let day = CivilDay(date, timeZone: timeZone)
        object.setValue(day.year, forKey: prefix + "Year")
        object.setValue(day.month, forKey: prefix + "Month")
        object.setValue(day.day, forKey: prefix + "Day")
    }

    private func readDay(_ prefix: String, from object: NSManagedObject, timeZone: TimeZone) throws -> Date {
        let day = CivilDay(
            year: try object.number(prefix + "Year").intValue,
            month: try object.number(prefix + "Month").intValue,
            day: try object.number(prefix + "Day").intValue)
        guard let date = day.date(in: timeZone) else { throw corrupt() }
        return date
    }

    private func validate(_ snapshot: LedgerSnapshot) throws {
        guard snapshot.expenses.allSatisfy(ExpenseRules.isValid),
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
        else { throw corrupt() }
        for expense in snapshot.expenses {
            if let place = expense.place {
                guard place.latitude.isFinite, place.longitude.isFinite,
                    (-90...90).contains(place.latitude), (-180...180).contains(place.longitude)
                else { throw corrupt() }
            }
        }
    }

    private func corrupt() -> CocoaError { CocoaError(.coderReadCorrupt) }
}

extension NSManagedObject {
    fileprivate func required<Value>(_ key: String) throws -> Value {
        guard let value = value(forKey: key) as? Value else { throw CocoaError(.coderReadCorrupt) }
        return value
    }
    fileprivate func number(_ key: String) throws -> NSNumber { try required(key) }
}
