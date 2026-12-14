//
//  AddBudgetViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Form state for creating a budget or editing one.
@MainActor
final class AddBudgetViewModel: ObservableObject {
    @Published var category = ""
    @Published var limit = ""
    @Published var period: BudgetPeriod = .monthly
    @Published var showingDeleteConfirmation = false
    @Published var alert: AlertContent?

    @Published private(set) var storedCategories: [Category] = []
    @Published private(set) var budgets: [Budget] = []

    /// Set when editing; `nil` when creating.
    let editingBudget: Budget?

    private let repository: BudgetRepository
    private let categoriesObserver: FetchedResultsObserver<Category>
    private let budgetsObserver: FetchedResultsObserver<Budget>

    init(
        budget: Budget? = nil,
        repository: BudgetRepository = BudgetRepository(),
        categoryRepository: CategoryRepository = CategoryRepository()
    ) {
        editingBudget = budget
        self.repository = repository
        categoriesObserver = categoryRepository.observeCategories()
        budgetsObserver = repository.observeBudgets()
        categoriesObserver.$objects.assign(to: &$storedCategories)
        budgetsObserver.$objects.assign(to: &$budgets)

        if let budget {
            category = budget.category ?? ""
            limit = AmountInput.text(for: budget.limit)
            period = BudgetPeriod(stored: budget.period)
        }
    }

    var isEditing: Bool { editingBudget != nil }
    var title: String { isEditing ? "Edit Budget" : "New Budget" }
    var saveButtonTitle: String { isEditing ? "Save Changes" : "Create Budget" }

    /// Spending categories that don't have a budget yet.
    var availableCategories: [String] {
        let budgeted = Set(budgets.compactMap { $0.category?.lowercased() })
        let custom = storedCategories.compactMap(\.name).filter { !CategoryRepository.isBuiltIn($0) }
        return (CategoryRepository.defaultCategories + custom).filter { !budgeted.contains($0.lowercased()) }
    }

    var canSave: Bool { !category.isEmpty && (AmountInput.parse(limit) ?? 0) > 0 }

    var periodFooter: String {
        "Counts spending from the start of each \(period.unit) and starts fresh when a new \(period.unit) begins."
    }

    /// Returns `true` when saved and the sheet can close; on failure `alert` is set.
    func save() -> Bool {
        guard let value = AmountInput.parse(limit) else {
            alert = AlertContent(error: ValidationError.invalidLimit, fallbackTitle: "Invalid Limit")
            return false
        }
        do {
            if let editingBudget {
                try repository.update(editingBudget, limit: value, period: period)
            } else {
                try repository.createBudget(category: category, limit: value, period: period)
            }
            return true
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Save Budget")
            return false
        }
    }

    /// Returns `true` when deleted and the sheet can close.
    func delete() -> Bool {
        guard let editingBudget else { return false }
        do {
            try repository.delete(editingBudget)
            return true
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Delete Budget")
            return false
        }
    }
}
