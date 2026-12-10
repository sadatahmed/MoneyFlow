//
//  AddCategoryView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet for a new category, or for changing an existing category's icon (built-in ones too).
/// Icons are real symbols picked from a searchable grid, not emoji.
struct AddCategoryView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: AddCategoryViewModel

    /// Called with the category's name after it is saved.
    var onCreated: (String) -> Void

    init(editingName: String? = nil, onCreated: @escaping (String) -> Void = { _ in }) {
        _viewModel = StateObject(wrappedValue: AddCategoryViewModel(editingName: editingName))
        self.onCreated = onCreated
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 5)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 8) {
                        IconBadge(
                            systemName: CategoryIconCatalog.option(viewModel.iconKey)?.symbol ?? "tag.fill",
                            size: 64,
                            filled: true,
                            largeGlyph: true
                        )
                        Text(viewModel.displayName)
                            .font(.headline)
                        if viewModel.isEditing {
                            Text(viewModel.isBuiltIn ? "Built-in category" : "Your category")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 4)

                    if !viewModel.isEditing {
                        FormCard(footer: "Custom categories can be used for both income and spending, and can have a budget.") {
                            FormRow(icon: "textformat", title: "Name") {
                                TextField("Category name", text: $viewModel.name)
                                    .multilineTextAlignment(.trailing)
                                    .textInputAutocapitalization(.words)
                                    .onChange(of: viewModel.name) { viewModel.nameChanged() }
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 18, weight: .medium))
                        TextField("Search icons", text: $viewModel.searchText)
                            .textInputAutocapitalization(.never)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(AppPalette.muted, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    if viewModel.groups.isEmpty {
                        PlaceholderView(icon: "magnifyingglass", message: "No icons match \"\(viewModel.searchText)\".")
                    }

                    ForEach(viewModel.groups) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(group.title)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                                .padding(.leading, 4)
                            LazyVGrid(columns: columns, spacing: 10) {
                                ForEach(group.options) { option in
                                    iconCell(option)
                                }
                            }
                            .padding(12)
                            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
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
            .primaryAction(viewModel.saveTitle, isEnabled: viewModel.canSave) {
                if let name = viewModel.save() {
                    onCreated(name)
                    dismiss()
                }
            }
            .alert($viewModel.alert)
        }
    }

    private func iconCell(_ option: CategoryIconOption) -> some View {
        let isSelected = option.key == viewModel.iconKey
        return Button {
            viewModel.pick(option.key)
        } label: {
            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? AppPalette.ink : AppPalette.muted)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        Image(systemName: option.symbol)
                            .font(.system(size: 19))
                            .foregroundStyle(isSelected ? AppPalette.inverseInk : AppPalette.ink)
                    }
                Text(option.title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    AddCategoryView()
}
