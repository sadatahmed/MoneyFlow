//
//  PersistenceController.swift
//  MoneyFlow
//
//  Created by Sadat Ahmed on 20/11/24.
//

import CoreData

/// Owns the Core Data stack.
///
/// Views and view models never touch this directly: they go through the repositories in
/// `Core/Repositories`, which receive the context they work on.
final class PersistenceController {
    /// The app's on-disk store.
    static let shared = PersistenceController()

    /// An in-memory store for SwiftUI previews, so previews never touch real data.
    static let preview = PersistenceController(inMemory: true)

    let container: NSPersistentContainer

    var viewContext: NSManagedObjectContext { container.viewContext }

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "MoneyFlow")
        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        }

        container.loadPersistentStores { _, error in
            if let error {
                print("Core Data failed to load: \(error.localizedDescription)")
            }
        }

        container.viewContext.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
        container.viewContext.automaticallyMergesChangesFromParent = true
    }
}

extension PersistenceController {
    /// Deletes every account, transaction, budget, goal, schedule and category.
    /// Objects are deleted one by one (not with a batch delete) so open screens update at once.
    func deleteAllData() throws {
        let context = viewContext
        for entityName in ["GoalEntry", "Goal", "Transaction", "RecurringTransaction", "Budget", "Account", "Category", "CategoryIcon"] {
            let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
            try context.fetch(request).forEach(context.delete)
        }
        try context.saveOrRollback()
    }
}

extension NSManagedObjectContext {
    /// Saves pending changes. On failure the changes are rolled back so the context never
    /// keeps half-applied edits (for example a balance updated without its transaction).
    func saveOrRollback() throws {
        guard hasChanges else { return }
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}
