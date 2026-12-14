//
//  FetchedResultsObserver.swift
//  MoneyFlow
//

import CoreData
import SwiftUI

/// Publishes the live results of a fetch request.
///
/// This is the view-model counterpart of SwiftUI's `@FetchRequest`: a view model holds one,
/// forwards `objects` into its own `@Published` state, and is notified whenever Core Data
/// inserts, deletes or updates a matching object.
final class FetchedResultsObserver<Entity: NSManagedObject>: NSObject, ObservableObject, NSFetchedResultsControllerDelegate {
    @Published private(set) var objects: [Entity] = []

    private let controller: NSFetchedResultsController<Entity>

    init(fetchRequest: NSFetchRequest<Entity>, context: NSManagedObjectContext) {
        controller = NSFetchedResultsController(
            fetchRequest: fetchRequest,
            managedObjectContext: context,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        super.init()
        controller.delegate = self

        do {
            try controller.performFetch()
            objects = controller.fetchedObjects ?? []
        } catch {
            print("Fetch for \(Entity.self) failed: \(error.localizedDescription)")
        }
    }

    func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        withAnimation(.default) {
            objects = self.controller.fetchedObjects ?? []
        }
    }
}
