//
//  AccountFormView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet for creating or editing an account. Form state lives in `AccountFormViewModel`.
struct AccountFormView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: AccountFormViewModel

    /// Pass an account to edit it; leave `nil` to create one.
    init(account: Account? = nil) {
        _viewModel = StateObject(wrappedValue: AccountFormViewModel(account: account))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        FormSectionTitle("Type")
                        ForEach(AccountType.allCases) { type in
                            OptionRow(
                                icon: type.icon,
                                title: type.title,
                                subtitle: type.summary,
                                isSelected: viewModel.type == type
                            ) {
                                viewModel.type = type
                            }
                        }
                    }

                    FormCard("Details") {
                        FormRow(icon: "textformat", title: "Name") {
                            TextField(viewModel.namePlaceholder, text: $viewModel.name)
                                .multilineTextAlignment(.trailing)
                                .textInputAutocapitalization(.never)
                                .frame(maxWidth: 190)
                        }
                        FormDivider()
                        FormRow(icon: "star.fill", title: "Default account") {
                            Toggle("Default account", isOn: $viewModel.isDefault)
                                .labelsHidden()
                        }
                    }

                    VStack(spacing: 8) {
                        Text(viewModel.balanceLabel.uppercased())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        AmountField(text: $viewModel.balance)
                        if let footer = viewModel.balanceFooter {
                            Text(footer)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                    if viewModel.isEditing {
                        Button {
                            viewModel.showingDeleteConfirmation = true
                        } label: {
                            Label("Delete Account", systemImage: "trash")
                        }
                        .buttonStyle(SecondaryButtonStyle(isDestructive: true))
                    }
                }
                .padding(20)
                .animation(.snappy, value: viewModel.type)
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
            .alert("Delete \(viewModel.name)?", isPresented: $viewModel.showingDeleteConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Delete Account", role: .destructive) {
                    if viewModel.delete() { dismiss() }
                }
            } message: {
                Text(viewModel.deleteMessage)
            }
            .alert($viewModel.alert)
        }
    }
}

#Preview {
    AccountFormView()
}
