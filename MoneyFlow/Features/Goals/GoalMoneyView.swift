//
//  GoalMoneyView.swift
//  MoneyFlow
//

import SwiftUI

/// "Add Money" / "Take Out" sheet for a goal. Form state lives in `GoalMoneyViewModel`.
struct GoalMoneyView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: GoalMoneyViewModel

    init(goal: Goal, isTakingOut: Bool) {
        _viewModel = StateObject(wrappedValue: GoalMoneyViewModel(goal: goal, isTakingOut: isTakingOut))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 4) {
                        Text(viewModel.headerText)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                            .lineLimit(1)
                        AmountField(text: $viewModel.amount, autoFocus: true)
                        if let hint = viewModel.validationHint {
                            Label(hint, systemImage: "exclamationmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(AppPalette.warning)
                        } else {
                            Text(viewModel.afterText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    FormCard(footer: viewModel.switchFooter) {
                        FormRow(icon: "building.columns.fill", title: viewModel.switchTitle) {
                            Toggle(viewModel.switchTitle, isOn: $viewModel.usesAccount)
                                .labelsHidden()
                                .tint(AppPalette.ink)
                                .disabled(!viewModel.hasAccounts)
                        }
                        if viewModel.usesAccount && viewModel.hasAccounts {
                            FormDivider()
                            FormRow(icon: viewModel.account?.accountType.icon ?? "building.columns.fill", title: viewModel.isTakingOut ? "To" : "From") {
                                Menu {
                                    Picker("Account", selection: $viewModel.account) {
                                        ForEach(viewModel.accounts) { account in
                                            Text("\(account.wrappedName) · \(account.balance.formattedCurrency)")
                                                .tag(Optional(account))
                                        }
                                    }
                                } label: {
                                    MenuValueLabel(text: viewModel.account?.wrappedName ?? "Choose account", isPlaceholder: viewModel.account == nil)
                                }
                            }
                        }
                    }

                    FormCard("Details") {
                        FormRow(icon: "calendar", title: "Date") {
                            DatePill(title: "Date", date: $viewModel.date)
                        }
                        FormDivider()
                        FormRow(icon: "text.alignleft", title: "Note") {
                            TextField("Optional", text: $viewModel.note)
                                .multilineTextAlignment(.trailing)
                                .textInputAutocapitalization(.sentences)
                                .frame(width: 180)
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
            .primaryAction(viewModel.title, isEnabled: viewModel.canSave) {
                if viewModel.save() { dismiss() }
            }
            .alert($viewModel.alert)
        }
    }
}
