//
//  BudgetRepository.swift
//  MoneyFlow
//

import CoreData

/// All reads and writes of `Budget` objects. One budget per category.
final class BudgetRepository {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext = PersistenceController.shared.viewContext) {
        self.context = context
    }

    /// Every budget, sorted by category.
    func observeBudgets() -> FetchedResultsObserver<Budget> {
        let request: NSFetchRequest<Budget> = Budget.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Budget.category, ascending: true)]
        return FetchedResultsObserver(fetchRequest: request, context: context)
    }

    func budgets(forCategory category: String) throws -> [Budget] {
        let request: NSFetchRequest<Budget> = Budget.fetchRequest()
        request.predicate = NSPredicate(format: "category ==[c] %@", category)
        return try context.fetch(request)
    }

    @discardableResult
    func createBudget(category: String, limit: Double, period: BudgetPeriod) throws -> Budget {
        guard limit > 0 else { throw ValidationError.invalidLimit }
        guard try budgets(forCategory: category).isEmpty else {
            throw ValidationError.duplicateBudget(category: category)
        }

        let budget = Budget(context: context)
        budget.id = UUID()
        budget.category = category
        budget.limit = limit
        budget.period = period.rawValue
        budget.spent = 0 // Unused: spending is derived from transactions (see `BudgetProgress`).
        try context.saveOrRollback()
        return budget
    }

    func update(_ budget: Budget, limit: Double, period: BudgetPeriod) throws {
        guard limit > 0 else { throw ValidationError.invalidLimit }
        budget.limit = limit
        budget.period = period.rawValue
        try context.saveOrRollback()
    }

    func delete(_ budget: Budget) throws {
        context.delete(budget)
        try context.saveOrRollback()
    }
}
