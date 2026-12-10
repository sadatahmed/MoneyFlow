//
//  AddBudgetView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet for creating or editing a budget. Form state lives in `AddBudgetViewModel`.
struct AddBudgetView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: AddBudgetViewModel

    /// Pass a budget to edit it; leave `nil` to create one.
    init(budget: Budget? = nil) {
        _viewModel = StateObject(wrappedValue: AddBudgetViewModel(budget: budget))
    }

    private let columns = [GridItem(.adaptive(minimum: 78), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    if viewModel.isEditing {
                        VStack(spacing: 8) {
                            IconBadge(systemName: CategoryStyle.icon(for: viewModel.category), size: 56, filled: true)
                            Text(viewModel.category)
                                .font(.headline)
                        }
                    }

                    VStack(spacing: 4) {
                        Text("Spending limit")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                        AmountField(text: $viewModel.limit, autoFocus: viewModel.isEditing)
                    }

                    if !viewModel.isEditing {
                        categoryPicker
                    }

                    FormCard("Period", footer: viewModel.periodFooter) {
                        Picker("Period", selection: $viewModel.period) {
                            ForEach(BudgetPeriod.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .padding(12)
                    }

                    if viewModel.isEditing {
                        Button {
                            viewModel.showingDeleteConfirmation = true
                        } label: {
                            Label("Delete Budget", systemImage: "trash")
                        }
                        .buttonStyle(SecondaryButtonStyle(isDestructive: true))
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle(viewModel.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .primaryAction(viewModel.saveButtonTitle, isEnabled: viewModel.canSave) {
                if viewModel.save() { dismiss() }
            }
            .alert("Delete this budget?", isPresented: $viewModel.showingDeleteConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Delete Budget", role: .destructive) {
                    if viewModel.delete() { dismiss() }
                }
            } message: {
                Text("Your transactions are not affected.")
            }
            .alert($viewModel.alert)
        }
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Category")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.leading, 4)

            if viewModel.availableCategories.isEmpty {
                Text("Every category already has a budget.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(viewModel.availableCategories, id: \.self) { name in
                        ChoiceTile(title: name, icon: CategoryStyle.icon(for: name), isSelected: viewModel.category == name) {
                            viewModel.category = name
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    AddBudgetView()
}
