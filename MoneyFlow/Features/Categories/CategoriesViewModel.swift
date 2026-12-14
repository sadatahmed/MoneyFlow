//
//  CategoriesViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// State for the category manager in Settings.
@MainActor
final class CategoriesViewModel: ObservableObject {
    @Published private(set) var categories: [Category] = []
    @Published var showingAdd = false
    @Published var alert: AlertContent?

    private let repository: CategoryRepository
    private let observer: FetchedResultsObserver<Category>

    init(repository: CategoryRepository = CategoryRepository()) {
        self.repository = repository
        observer = repository.observeCategories()
        observer.$objects.assign(to: &$categories)
    }

    var customCategories: [Category] {
        categories.filter { !CategoryRepository.isBuiltIn($0.name ?? "") }
    }

    var spendingCategories: [String] { CategoryRepository.defaultCategories }
    var incomeCategories: [String] { CategoryRepository.incomeCategories }

    func delete(_ category: Category) {
        do {
            try repository.delete(category)
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Delete")
        }
    }
}
