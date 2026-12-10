//
//  CategoriesView.swift
//  MoneyFlow
//

import SwiftUI

/// Lists built-in and custom categories. Custom ones can be added and deleted; tapping any
/// category changes its icon.
struct CategoriesView: View {
    @StateObject private var viewModel = CategoriesViewModel()
    @State private var editing: EditingCategory?

    private struct EditingCategory: Identifiable {
        let name: String
        var id: String { name }
    }

    var body: some View {
        List {
            Section {
                if viewModel.customCategories.isEmpty {
                    Text("Categories you add appear here.")
                        .foregroundStyle(.secondary)
                }
                ForEach(viewModel.customCategories) { category in
                    row(category.name ?? "")
                        .swipeActions {
                            Button(role: .destructive) {
                                viewModel.delete(category)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
                Button {
                    viewModel.showingAdd = true
                } label: {
                    Label("Add Category", systemImage: "plus")
                }
            } header: {
                Text("Your categories")
            } footer: {
                Text("Tap a category to change its icon. Deleting a category keeps it on past transactions.")
            }

            Section("Spending") {
                ForEach(viewModel.spendingCategories, id: \.self, content: row)
            }

            Section("Income") {
                ForEach(viewModel.incomeCategories, id: \.self, content: row)
            }
        }
        .navigationTitle("Categories")
        .sheet(isPresented: $viewModel.showingAdd) {
            AddCategoryView()
        }
        .sheet(item: $editing) { category in
            AddCategoryView(editingName: category.name)
        }
        .alert($viewModel.alert)
    }

    private func row(_ name: String) -> some View {
        Button {
            editing = EditingCategory(name: name)
        } label: {
            HStack(spacing: 12) {
                IconBadge(systemName: CategoryStyle.icon(for: name), size: 40)
                Text(name)
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
