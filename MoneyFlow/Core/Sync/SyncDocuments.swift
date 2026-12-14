//
//  SyncDocuments.swift
//  MoneyFlow
//

import CoreData
import FirebaseFirestore

/// How each synced table is stored in Firestore: `users/{uid}/{collection}/{docId}`, with the
/// same field names, value formats (dates as milliseconds) and ids as the Android app.
///
/// Every document carries `deleted` (deletions are kept as markers so other phones learn about
/// them) and `updatedAt` (server time, used to fetch only what changed since the last sync).
enum SyncDocuments {
    static let deleted = "deleted"
    static let updatedAt = "updatedAt"

    static func tombstone() -> [String: Any] {
        [deleted: true, updatedAt: FieldValue.serverTimestamp()]
    }

    private static func stamped(_ fields: [String: Any]) -> [String: Any] {
        fields.merging([deleted: false, updatedAt: FieldValue.serverTimestamp()]) { _, new in new }
    }

    // MARK: - Writing

    /// The current row as a document, or `nil` if it was deleted (uploaded as a deletion marker).
    static func document(for table: SyncedTable, rowID: String, in context: NSManagedObjectContext) -> [String: Any]? {
        guard let object = find(table, rowID, in: context) else { return nil }
        switch object {
        case let account as Account:
            return stamped([
                "id": rowID, "name": account.name ?? "", "type": account.type ?? "checking", "balance": account.balance,
                // The balance before any transaction, so each phone can rebuild the balance.
                "openingBalance": account.balance - transactionSum(account),
                "isDefault": account.isDefault, "createdAt": millis(account.createdAt) ?? 0
            ])
        case let transaction as Transaction:
            return stamped([
                "id": rowID, "amount": transaction.amount, "category": transaction.category ?? "",
                "date": millis(transaction.date) ?? 0, "note": transaction.note ?? "", "type": transaction.type ?? "expense",
                "accountId": transaction.account?.syncID ?? NSNull(), "isRecurring": transaction.isRecurring
            ])
        case let recurring as RecurringTransaction:
            return stamped([
                "id": rowID, "transactionId": recurring.transaction?.syncID ?? "", "frequency": recurring.frequency ?? "monthly",
                "startDate": millis(recurring.startDate) ?? 0, "endDate": millis(recurring.endDate) ?? NSNull(),
                "lastProcessed": millis(recurring.lastProcessed) ?? NSNull()
            ])
        case let budget as Budget:
            return stamped(["id": rowID, "category": budget.category ?? "", "limit": budget.limit, "period": budget.period ?? "monthly"])
        case let category as Category:
            return stamped(["id": rowID, "name": category.name ?? "", "createdAt": millis(category.createdAt) ?? 0])
        case let icon as CategoryIcon:
            return stamped(["name": icon.name ?? rowID, "iconKey": icon.iconKey ?? ""])
        case let goal as Goal:
            return stamped([
                "id": rowID, "name": goal.name ?? "", "iconKey": goal.iconKey ?? "savings", "target": goal.target,
                "targetDate": millis(goal.targetDate) ?? 0, "createdAt": millis(goal.createdAt) ?? 0
            ])
        case let entry as GoalEntry:
            return stamped([
                "id": rowID, "goalId": entry.goal?.syncID ?? "", "amount": entry.amount, "date": millis(entry.date) ?? 0,
                "note": entry.note ?? "",
                "accountId": syncID(ofEntity: "Account", localID: entry.accountID, in: context) ?? NSNull(),
                "transactionId": syncID(ofEntity: "Transaction", localID: entry.transactionID, in: context) ?? NSNull()
            ])
        default:
            return nil
        }
    }

    // MARK: - Reading

    static func isDeleted(_ doc: DocumentSnapshot) -> Bool { doc.get(deleted) as? Bool == true }

    static func openingBalance(_ doc: DocumentSnapshot) -> Double {
        number(doc, "openingBalance") ?? number(doc, "balance") ?? 0
    }

    /// Saves one downloaded document into Core Data (insert, update or delete).
    static func apply(_ table: SyncedTable, _ doc: DocumentSnapshot, in context: NSManagedObjectContext) {
        let rowID = SyncIdentity.rowID(fromDocumentID: doc.documentID)
        if isDeleted(doc) {
            find(table, rowID, in: context).map(context.delete)
            return
        }
        switch table {
        case .accounts:
            let account = (find(.accounts, rowID, in: context) as? Account) ?? newObject(Account.self, rowID, in: context)
            account.name = doc.get("name") as? String ?? ""
            account.type = doc.get("type") as? String ?? "checking"
            account.isDefault = doc.get("isDefault") as? Bool ?? false
            account.createdAt = date(doc, "createdAt") ?? account.createdAt ?? Date()
            account.balance = openingBalance(doc) + transactionSum(account)

        case .transactions:
            let transaction = (find(.transactions, rowID, in: context) as? Transaction) ?? newObject(Transaction.self, rowID, in: context)
            transaction.amount = number(doc, "amount") ?? 0
            transaction.category = doc.get("category") as? String ?? ""
            transaction.date = date(doc, "date") ?? Date()
            transaction.note = doc.get("note") as? String ?? ""
            transaction.type = doc.get("type") as? String ?? "expense"
            transaction.isRecurring = doc.get("isRecurring") as? Bool ?? false
            if let accountID = doc.get("accountId") as? String {
                transaction.account = (find(.accounts, accountID, in: context) as? Account) ?? placeholderAccount(accountID, in: context)
            } else {
                transaction.account = nil
            }

        case .recurring:
            let recurring = (find(.recurring, rowID, in: context) as? RecurringTransaction) ?? newObject(RecurringTransaction.self, rowID, in: context)
            recurring.frequency = doc.get("frequency") as? String ?? "monthly"
            recurring.startDate = date(doc, "startDate")
            recurring.endDate = date(doc, "endDate")
            recurring.lastProcessed = date(doc, "lastProcessed")
            if let transactionID = doc.get("transactionId") as? String {
                recurring.transaction = find(.transactions, transactionID, in: context) as? Transaction
            }

        case .budgets:
            let category = doc.get("category") as? String ?? ""
            // Two phones made a budget for the same category: every phone keeps the lower id.
            let clashes = fetch(Budget.self, NSPredicate(format: "category ==[c] %@ AND syncID != %@", category, rowID), in: context)
            if clashes.contains(where: { ($0.syncID ?? "") < rowID }) { return }
            clashes.forEach(context.delete)
            let budget = (find(.budgets, rowID, in: context) as? Budget) ?? newObject(Budget.self, rowID, in: context)
            budget.category = category
            budget.limit = number(doc, "limit") ?? 0
            budget.period = doc.get("period") as? String ?? "monthly"
            budget.spent = 0

        case .categories:
            let name = doc.get("name") as? String ?? ""
            let clashes = fetch(Category.self, NSPredicate(format: "name ==[c] %@ AND syncID != %@", name, rowID), in: context)
            if clashes.contains(where: { ($0.syncID ?? "") < rowID }) { return }
            clashes.forEach(context.delete)
            let category = (find(.categories, rowID, in: context) as? Category) ?? newObject(Category.self, rowID, in: context)
            category.name = name
            category.createdAt = date(doc, "createdAt") ?? category.createdAt ?? Date()

        case .categoryIcons:
            let name = doc.get("name") as? String ?? rowID
            let icon = (find(.categoryIcons, name, in: context) as? CategoryIcon) ?? CategoryIcon(context: context)
            icon.name = name
            icon.iconKey = doc.get("iconKey") as? String ?? ""

        case .goals:
            let goal = (find(.goals, rowID, in: context) as? Goal) ?? newObject(Goal.self, rowID, in: context)
            fill(goal, from: doc)

        case .goalEntries:
            let entry = (find(.goalEntries, rowID, in: context) as? GoalEntry) ?? newObject(GoalEntry.self, rowID, in: context)
            entry.amount = number(doc, "amount") ?? 0
            entry.date = date(doc, "date") ?? Date()
            entry.note = doc.get("note") as? String ?? ""
            if let goalID = doc.get("goalId") as? String, !goalID.isEmpty {
                entry.goal = (find(.goals, goalID, in: context) as? Goal) ?? placeholderGoal(goalID, in: context)
            }
            entry.accountID = (doc.get("accountId") as? String).flatMap { (find(.accounts, $0, in: context) as? Account)?.id }
            entry.transactionID = (doc.get("transactionId") as? String).flatMap { (find(.transactions, $0, in: context) as? Transaction)?.id }
        }
    }

    // MARK: - Lookups

    static func find(_ table: SyncedTable, _ rowID: String, in context: NSManagedObjectContext) -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: table.entityName)
        request.predicate = table == .categoryIcons
            ? NSPredicate(format: "name == %@", rowID)
            : NSPredicate(format: "syncID == %@", rowID)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    /// Sum of an account's transactions; with its balance this gives the opening balance.
    static func transactionSum(_ account: Account) -> Double {
        ((account.transactions?.allObjects as? [Transaction]) ?? []).filter { !$0.isDeleted }.reduce(0) { $0 + $1.amount }
    }

    /// Same day, account, amount, category and note: the same transaction on two phones.
    static func fingerprint(_ doc: DocumentSnapshot) -> String {
        fingerprint(date: date(doc, "date") ?? .distantPast, accountID: doc.get("accountId") as? String ?? "",
                    amount: number(doc, "amount") ?? 0, category: doc.get("category") as? String ?? "", note: doc.get("note") as? String ?? "")
    }

    static func fingerprint(_ transaction: Transaction) -> String {
        fingerprint(date: transaction.wrappedDate, accountID: transaction.account?.syncID ?? "", amount: transaction.amount,
                    category: transaction.wrappedCategory, note: transaction.wrappedNote)
    }

    // MARK: - Helpers

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static func fingerprint(date: Date, accountID: String, amount: Double, category: String, note: String) -> String {
        [dayFormatter.string(from: date), accountID, String(Int64((amount * 100).rounded())),
         category.trimmingCharacters(in: .whitespaces).lowercased(), note.trimmingCharacters(in: .whitespaces).lowercased()]
            .joined(separator: "|")
    }

    private static func fill(_ goal: Goal, from doc: DocumentSnapshot) {
        goal.name = doc.get("name") as? String ?? ""
        goal.iconKey = doc.get("iconKey") as? String ?? "savings"
        goal.target = number(doc, "target") ?? 0
        goal.targetDate = date(doc, "targetDate") ?? goal.targetDate ?? Date()
        goal.createdAt = date(doc, "createdAt") ?? goal.createdAt ?? Date()
    }

    private static func newObject<T: NSManagedObject>(_ type: T.Type, _ rowID: String, in context: NSManagedObjectContext) -> T {
        let object = T(context: context)
        object.setValue(rowID, forKey: "syncID")
        if object.entity.attributesByName["id"] != nil {
            object.setValue(UUID(uuidString: rowID) ?? UUID(), forKey: "id")
        }
        return object
    }

    /// A transaction can arrive before its account; the account's own document fills this in.
    private static func placeholderAccount(_ rowID: String, in context: NSManagedObjectContext) -> Account {
        let account = newObject(Account.self, rowID, in: context)
        account.name = "Account"
        account.type = AccountType.checking.rawValue
        account.createdAt = Date()
        return account
    }

    private static func placeholderGoal(_ rowID: String, in context: NSManagedObjectContext) -> Goal {
        let goal = newObject(Goal.self, rowID, in: context)
        goal.name = "Goal"
        goal.createdAt = Date()
        goal.targetDate = Date()
        return goal
    }

    private static func fetch<T: NSManagedObject>(_ type: T.Type, _ predicate: NSPredicate, in context: NSManagedObjectContext) -> [T] {
        let request = NSFetchRequest<T>(entityName: String(describing: type))
        request.predicate = predicate
        return (try? context.fetch(request)) ?? []
    }

    private static func syncID(ofEntity entity: String, localID: UUID?, in context: NSManagedObjectContext) -> String? {
        guard let localID else { return nil }
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        request.predicate = NSPredicate(format: "id == %@", localID as CVarArg)
        request.fetchLimit = 1
        return (try? context.fetch(request).first)?.value(forKey: "syncID") as? String
    }

    private static func millis(_ date: Date?) -> Int64? {
        date.map { Int64(($0.timeIntervalSince1970 * 1000).rounded()) }
    }

    private static func date(_ doc: DocumentSnapshot, _ field: String) -> Date? {
        guard let value = doc.get(field) else { return nil }
        if let number = value as? NSNumber { return Date(timeIntervalSince1970: number.doubleValue / 1000) }
        if let timestamp = value as? Timestamp { return timestamp.dateValue() }
        return nil
    }

    private static func number(_ doc: DocumentSnapshot, _ field: String) -> Double? {
        (doc.get(field) as? NSNumber)?.doubleValue
    }
}
