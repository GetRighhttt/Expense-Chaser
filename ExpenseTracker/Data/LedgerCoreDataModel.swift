import CoreData

/// One schema is shared by the iPhone app and the SQLite-backed Swift package tests.
enum LedgerCoreDataModel {
    static func version1() -> NSManagedObjectModel {
        let expense = entity(
            "LedgerExpense",
            attributes: [
                attribute("id", .UUIDAttributeType), attribute("title", .stringAttributeType),
                attribute("cents", .integer64AttributeType), attribute("category", .stringAttributeType),
                attribute("order", .integer64AttributeType),
                attribute("placeName", .stringAttributeType, optional: true),
                attribute("latitude", .doubleAttributeType, optional: true),
                attribute("longitude", .doubleAttributeType, optional: true),
            ] + dayAttributes("day"), unique: "id")
        let budget = entity(
            "LedgerBudget",
            attributes: [
                attribute("key", .stringAttributeType), attribute("month", .stringAttributeType),
                attribute("category", .stringAttributeType, optional: true),
                attribute("cents", .integer64AttributeType),
            ], unique: "key")
        let bill = entity(
            "LedgerBill",
            attributes: [
                attribute("id", .UUIDAttributeType), attribute("title", .stringAttributeType),
                attribute("cents", .integer64AttributeType), attribute("category", .stringAttributeType),
                attribute("frequency", .stringAttributeType), attribute("paused", .booleanAttributeType),
                attribute("order", .integer64AttributeType),
            ] + dayAttributes("anchor") + dayAttributes("due"), unique: "id")
        let settlement = entity(
            "LedgerSettlement",
            attributes: [
                attribute("id", .stringAttributeType),
                attribute("expenseID", .UUIDAttributeType, optional: true),
                attribute("order", .integer64AttributeType),
            ] + dayAttributes("due"), unique: "id")
        let metadata = entity(
            "LedgerMetadata",
            attributes: [
                attribute("key", .stringAttributeType), attribute("value", .stringAttributeType),
            ], unique: "key")

        let payments = relationship("settlements", to: settlement, many: true, deleteRule: .cascadeDeleteRule)
        let schedule = relationship("bill", to: bill, many: false, deleteRule: .nullifyDeleteRule)
        payments.inverseRelationship = schedule
        schedule.inverseRelationship = payments
        bill.properties.append(payments)
        settlement.properties.append(schedule)

        let model = NSManagedObjectModel()
        model.versionIdentifiers = ["LedgerV1"]
        model.entities = [expense, budget, bill, settlement, metadata]
        return model
    }

    private static func entity(_ name: String, attributes: [NSAttributeDescription], unique: String)
        -> NSEntityDescription
    {
        let value = NSEntityDescription()
        value.name = name
        value.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        value.properties = attributes
        value.uniquenessConstraints = [[unique]]
        return value
    }

    private static func attribute(_ name: String, _ type: NSAttributeType, optional: Bool = false)
        -> NSAttributeDescription
    {
        let value = NSAttributeDescription()
        value.name = name
        value.attributeType = type
        value.isOptional = optional
        return value
    }

    private static func dayAttributes(_ prefix: String) -> [NSAttributeDescription] {
        ["Year", "Month", "Day"].map { attribute(prefix + $0, .integer32AttributeType) }
    }

    private static func relationship(
        _ name: String, to destination: NSEntityDescription, many: Bool, deleteRule: NSDeleteRule
    ) -> NSRelationshipDescription {
        let value = NSRelationshipDescription()
        value.name = name
        value.destinationEntity = destination
        value.minCount = 0
        value.maxCount = many ? 0 : 1
        value.isOptional = true
        value.deleteRule = deleteRule
        return value
    }
}
