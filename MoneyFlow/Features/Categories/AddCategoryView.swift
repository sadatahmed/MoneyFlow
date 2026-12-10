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

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    IconBadge(
                        systemName: CategoryIconCatalog.option(viewModel.iconKey)?.symbol ?? "tag.fill",
                        size: 72,
                        filled: true,
                        largeGlyph: true
                    )
                    .padding(.top, 8)

                    if viewModel.isEditing {
                        VStack(spacing: 2) {
                            Text(viewModel.displayName)
                                .font(.title3.weight(.semibold))
                            Text(viewModel.isBuiltIn ? "Built-in category" : "Your category")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        TextField("Category name", text: $viewModel.name)
                            .font(.title3.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .textInputAutocapitalization(.never)
                            .focused($nameFocused)
                            .padding(.vertical, 14)
                            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .onChange(of: viewModel.name) { viewModel.nameChanged() }
                        Text("Custom categories can be used for both income and spending, and can have a budget.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    InlineSearchField(text: $viewModel.searchText, prompt: "Search icons", prominentIcon: true)

                    if viewModel.groups.isEmpty {
                        Text("No icons match \"\(viewModel.searchText.trimmingCharacters(in: .whitespaces))\"")
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.vertical, 24)
                    }

                    ForEach(viewModel.groups) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(group.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                                .padding(.leading, 4)
                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(group.options) { option in
                                    iconCell(option)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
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
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let name = viewModel.save() {
                            onCreated(name)
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(!viewModel.canSave)
                }
            }
            .task {
                guard !viewModel.isEditing else { return }
                try? await Task.sleep(for: .milliseconds(300))
                nameFocused = true
            }
            .alert($viewModel.alert)
        }
    }

    /// One icon in the picker grid. Read aloud by its name, e.g. "Coffee, selected".
    private func iconCell(_ option: CategoryIconOption) -> some View {
        let isSelected = option.key == viewModel.iconKey
        return Button {
            viewModel.pick(option.key)
        } label: {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(isSelected ? AppPalette.ink : Color.secondarySystemGroupedBackground)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Image(systemName: option.symbol)
                        .font(.system(size: 28))
                        .foregroundStyle(isSelected ? AppPalette.inverseInk : AppPalette.ink)
                }
                .animation(.easeOut(duration: 0.2), value: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    AddCategoryView()
}
