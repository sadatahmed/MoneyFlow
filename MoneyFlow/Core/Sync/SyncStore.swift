//
//  SyncStore.swift
//  MoneyFlow
//
//  The local half of cloud sync: which tables sync, the string id each row is known by in the
//  cloud, and the queue of rows changed on this phone that still need uploading.
//

import CoreData

/// Every table that syncs. `rawValue` is the Firestore collection, the same as on Android, so
/// iPhones and Android phones signed in to one account share one set of data.
enum SyncedTable: String, CaseIterable {
    case accounts, transactions, recurring, budgets, categories, categoryIcons, goals, goalEntries

    var entityName: String {
        switch self {
        case .accounts: return "Account"
        case .transactions: return "Transaction"
        case .recurring: return "RecurringTransaction"
        case .budgets: return "Budget"
        case .categories: return "Category"
        case .categoryIcons: return "CategoryIcon"
        case .goals: return "Goal"
        case .goalEntries: return "GoalEntry"
        }
    }

    static func forEntity(_ name: String?) -> SyncedTable? {
        allCases.first { $0.entityName == name }
    }

    /// Accounts first so transactions can be linked to them; balances are rebuilt at the end.
    static let applyOrder: [SyncedTable] = [.accounts, .categories, .categoryIcons, .budgets, .transactions, .recurring, .goals, .goalEntries]
}

/// Ids shared with the cloud. Rows made on this phone use their UUID in lower case (like Android's);
/// built-in categories use "default-food" so two phones never list "Food" twice.
enum SyncIdentity {
    static func defaultCategoryID(_ name: String) -> String { "default-" + name.lowercased() }

    /// The id a row is known by in the cloud. Category icons are keyed by category name.
    static func rowID(of object: NSManagedObject) -> String? {
        if let icon = object as? CategoryIcon { return icon.name }
        return object.value(forKey: "syncID") as? String
    }

    /// Gives a new row its cloud id. Runs before every save, so no screen has to remember.
    static func assignIfNeeded(_ object: NSManagedObject) {
        guard !(object is CategoryIcon), !(object is SyncOutbox),
              object.entity.attributesByName["syncID"] != nil,
              object.value(forKey: "syncID") == nil else { return }
        if let category = object as? Category, let name = category.name, CategoryRepository.isBuiltIn(name) {
            category.syncID = defaultCategoryID(name)
            return
        }
        let uuid = object.value(forKey: "id") as? UUID ?? UUID()
        object.setValue(uuid.uuidString.lowercased(), forKey: "syncID")
    }

    /// Gives every row saved before sync existed its cloud id. Safe to run on every launch.
    static func backfill(in context: NSManagedObjectContext) {
        for table in SyncedTable.allCases where table != .categoryIcons {
            let request = NSFetchRequest<NSManagedObject>(entityName: table.entityName)
            request.predicate = NSPredicate(format: "syncID == nil")
            (try? context.fetch(request))?.forEach(assignIfNeeded)
        }
        try? context.saveOrRollback()
    }

    /// Firestore ids can't contain "/"; encode like Java's URLEncoder so both apps agree.
    static func documentID(_ rowID: String) -> String {
        var result = ""
        for byte in rowID.utf8 {
            switch byte {
            case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"), UInt8(ascii: "0")...UInt8(ascii: "9"),
                 UInt8(ascii: "."), UInt8(ascii: "-"), UInt8(ascii: "*"), UInt8(ascii: "_"):
                result.append(Character(UnicodeScalar(byte)))
            case UInt8(ascii: " "):
                result.append("+")
            default:
                result.append(String(format: "%%%02X", byte))
            }
        }
        return result
    }

    static func rowID(fromDocumentID id: String) -> String {
        id.replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? id
    }
}

/// Queues every synced row changed on this phone, as part of the same save, so nothing is lost
/// if the app closes before uploading. Downloaded changes are saved with `isApplying` on, so
/// they aren't uploaded again.
final class SyncTracker {
    static let shared = SyncTracker()

    /// On while saving changes that came from the cloud.
    var isApplying = false
    private var observer: NSObjectProtocol?

    func install(on context: NSManagedObjectContext) {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: .NSManagedObjectContextWillSave, object: context, queue: nil) { [weak self] _ in
            self?.willSave(context)
        }
    }

    private func willSave(_ context: NSManagedObjectContext) {
        context.insertedObjects.forEach(SyncIdentity.assignIfNeeded)
        guard !isApplying else { return }
        let changed = context.insertedObjects
            .union(context.updatedObjects.filter(\.hasPersistentChangedValues))
            .union(context.deletedObjects)
        for object in changed {
            guard let table = SyncedTable.forEntity(object.entity.name), let rowID = SyncIdentity.rowID(of: object) else { continue }
            Self.queue(table, rowID, in: context)
        }
    }

    /// Adds (or refreshes) a row's place in the upload queue.
    static func queue(_ table: SyncedTable, _ rowID: String, in context: NSManagedObjectContext) {
        let request: NSFetchRequest<SyncOutbox> = SyncOutbox.fetchRequest()
        request.predicate = NSPredicate(format: "entityName == %@ AND rowID == %@", table.rawValue, rowID)
        request.fetchLimit = 1
        let entry = (try? context.fetch(request).first) ?? SyncOutbox(context: context)
        entry.entityName = table.rawValue
        entry.rowID = rowID
        entry.queuedAt = Date()
    }

    /// Queues every row of every synced table, for a full upload.
    static func queueEverything(in context: NSManagedObjectContext) {
        for table in SyncedTable.allCases {
            let request = NSFetchRequest<NSManagedObject>(entityName: table.entityName)
            for object in (try? context.fetch(request)) ?? [] {
                if let rowID = SyncIdentity.rowID(of: object) { queue(table, rowID, in: context) }
            }
        }
    }

    static func clearOutbox(in context: NSManagedObjectContext) {
        let request: NSFetchRequest<SyncOutbox> = SyncOutbox.fetchRequest()
        (try? context.fetch(request))?.forEach(context.delete)
    }

    static func pendingCount(in context: NSManagedObjectContext) -> Int {
        (try? context.count(for: SyncOutbox.fetchRequest())) ?? 0
    }

    static func isPending(_ table: SyncedTable, _ rowID: String, in context: NSManagedObjectContext) -> Bool {
        let request: NSFetchRequest<SyncOutbox> = SyncOutbox.fetchRequest()
        request.predicate = NSPredicate(format: "entityName == %@ AND rowID == %@", table.rawValue, rowID)
        return ((try? context.count(for: request)) ?? 0) > 0
    }
}

/// What this phone remembers about sync, in UserDefaults.
enum SyncPreferences {
    private static let defaults = UserDefaults.standard
    private static let setupKey = "sync.setupUID"
    private static let lastSyncedKey = "sync.lastSyncedAt"
    private static let syncedSettingsKey = "sync.syncedSettings"
    private static let settingsPendingKey = "sync.settingsPending"

    /// The account this phone finished turning sync on for.
    static var setupUID: String? {
        get { defaults.string(forKey: setupKey) }
        set { defaults.set(newValue, forKey: setupKey) }
    }

    static var lastSyncedAt: Date? {
        get { defaults.object(forKey: lastSyncedKey) as? Date }
        set { defaults.set(newValue, forKey: lastSyncedKey) }
    }

    /// The name, currency and appearance as last uploaded or downloaded.
    static var syncedSettings: String? {
        get { defaults.string(forKey: syncedSettingsKey) }
        set { defaults.set(newValue, forKey: syncedSettingsKey) }
    }

    static var settingsPending: Bool {
        get { defaults.bool(forKey: settingsPendingKey) }
        set { defaults.set(newValue, forKey: settingsPendingKey) }
    }

    /// Server time (ms) of the newest change downloaded for a table, so only newer ones are fetched.
    static func watermark(_ uid: String, _ table: SyncedTable) -> Int64 {
        Int64(defaults.integer(forKey: "sync.watermark.\(uid).\(table.rawValue)"))
    }

    static func advanceWatermark(_ uid: String, _ table: SyncedTable, to millis: Int64) {
        if millis > watermark(uid, table) { defaults.set(Int(millis), forKey: "sync.watermark.\(uid).\(table.rawValue)") }
    }

    static func clearSetUp() {
        if let uid = setupUID {
            SyncedTable.allCases.forEach { defaults.removeObject(forKey: "sync.watermark.\(uid).\($0.rawValue)") }
        }
        [setupKey, lastSyncedKey, syncedSettingsKey, settingsPendingKey].forEach(defaults.removeObject)
    }
}
