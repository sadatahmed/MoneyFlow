//
//  CategoryRepository.swift
//  MoneyFlow
//

import CoreData

/// All reads and writes of transaction `Category` objects.
///
/// Built-in spending categories are stored (so they can be listed with custom ones and
/// budgeted). Income categories are a fixed list; custom categories are offered for both.
final class CategoryRepository {
    /// Spending categories every install starts with.
    static let defaultCategories = [
        "Food", "Groceries", "Transport", "Shopping", "Bills",
        "Rent", "Health", "Entertainment", "Education", "Investment", "Other"
    ]

    /// Categories offered when recording income.
    static let incomeCategories = ["Salary", "Business", "Freelance", "Gift", "Interest", "Refund", "Other"]

    static func isBuiltIn(_ name: String) -> Bool {
        (defaultCategories + incomeCategories).contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext = PersistenceController.shared.viewContext) {
        self.context = context
    }

    /// Every category, sorted by name.
    func observeCategories() -> FetchedResultsObserver<Category> {
        let request: NSFetchRequest<Category> = Category.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Category.name, ascending: true)]
        return FetchedResultsObserver(fetchRequest: request, context: context)
    }

    /// Creates a category, optionally with a chosen icon.
    /// - Throws: `CategoryError.duplicate` when a category with the same name (any case) exists.
    @discardableResult
    func createCategory(named name: String, iconKey: String? = nil) throws -> Category {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CategoryError.emptyName }
        guard try !exists(trimmed), !Self.isBuiltIn(trimmed) else { throw CategoryError.duplicate }

        let category = insertCategory(named: trimmed)
        if let iconKey { applyIcon(iconKey, toCategoryNamed: trimmed) }
        try context.saveOrRollback()
        return category
    }

    /// Deletes a custom category (and its chosen icon). Past transactions keep their category name.
    func delete(_ category: Category) throws {
        guard !Self.isBuiltIn(category.name ?? "") else { throw CategoryError.builtIn }
        if let name = category.name { iconEntry(for: name).map(context.delete) }
        context.delete(category)
        try context.saveOrRollback()
    }

    /// Gives a category (built-in ones included) a different icon.
    func setIcon(_ iconKey: String, forCategoryNamed name: String) throws {
        applyIcon(iconKey, toCategoryNamed: name)
        try context.saveOrRollback()
    }

    private func applyIcon(_ iconKey: String, toCategoryNamed name: String) {
        let key = name.trimmingCharacters(in: .whitespaces).lowercased()
        let entry = iconEntry(for: name) ?? CategoryIcon(context: context)
        entry.name = key
        entry.iconKey = iconKey
    }

    private func iconEntry(for name: String) -> CategoryIcon? {
        let request: NSFetchRequest<CategoryIcon> = CategoryIcon.fetchRequest()
        request.predicate = NSPredicate(format: "name == %@", name.trimmingCharacters(in: .whitespaces).lowercased())
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    /// Adds any default categories that are missing. Safe to call on every launch.
    func seedDefaultCategories() {
        do {
            for name in Self.defaultCategories where try !exists(name) {
                insertCategory(named: name)
            }
            try context.saveOrRollback()
        } catch {
            print("Error seeding categories: \(error.localizedDescription)")
        }
    }

    private func exists(_ name: String) throws -> Bool {
        let request: NSFetchRequest<Category> = Category.fetchRequest()
        request.predicate = NSPredicate(format: "name ==[c] %@", name)
        return try context.count(for: request) > 0
    }

    @discardableResult
    private func insertCategory(named name: String) -> Category {
        let category = Category(context: context)
        category.id = UUID()
        category.name = name
        category.createdAt = Date()
        return category
    }
}
