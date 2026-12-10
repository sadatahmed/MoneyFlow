//
//  AddCategoryViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Form state for a new category, or for changing an existing category's icon.
@MainActor
final class AddCategoryViewModel: ObservableObject {
    @Published var name = ""
    @Published var iconKey: String
    @Published var searchText = ""
    @Published var alert: AlertContent?

    /// Set when changing an existing category's icon; `nil` when creating one.
    let editingName: String?
    private let repository: CategoryRepository
    /// Until the user picks an icon, a new category's icon follows its name.
    private var pickedIcon = false

    init(editingName: String? = nil, repository: CategoryRepository = CategoryRepository()) {
        self.editingName = editingName
        self.repository = repository
        if let editingName {
            let chosen = CategoryIconStore.shared.choices[editingName.lowercased()]
            iconKey = CategoryIconCatalog.option(chosen)?.key ?? CategoryIconCatalog.suggestedKey(for: editingName)
            pickedIcon = true
        } else {
            iconKey = CategoryIconCatalog.suggestedKey(for: "")
        }
    }

    var isEditing: Bool { editingName != nil }
    var isBuiltIn: Bool { CategoryRepository.isBuiltIn(editingName ?? "") }
    var title: String { isEditing ? "Category Icon" : "New Category" }
    var saveTitle: String { isEditing ? "Save Icon" : "Create Category" }
    var displayName: String { editingName ?? (trimmedName.isEmpty ? "New category" : trimmedName) }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSave: Bool { isEditing || !trimmedName.isEmpty }

    var groups: [CategoryIconGroup] { CategoryIconCatalog.search(searchText) }

    func nameChanged() {
        guard !pickedIcon else { return }
        iconKey = CategoryIconCatalog.suggestedKey(for: trimmedName)
    }

    func pick(_ key: String) {
        iconKey = key
        pickedIcon = true
    }

    /// Returns the category's name when the sheet can close; on failure `alert` is set.
    func save() -> String? {
        do {
            if let editingName {
                try repository.setIcon(iconKey, forCategoryNamed: editingName)
                return editingName
            }
            return try repository.createCategory(named: name, iconKey: iconKey).name
        } catch {
            alert = AlertContent(error: error, fallbackTitle: isEditing ? "Couldn't Save Icon" : "Couldn't Add Category")
            return nil
        }
    }
}
