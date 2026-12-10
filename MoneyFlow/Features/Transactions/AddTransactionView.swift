//
//  AddTransactionView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet for adding or editing an income/expense. Form state lives in `AddTransactionViewModel`.
struct AddTransactionView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: AddTransactionViewModel

    /// - Parameters:
    ///   - transaction: pass to edit; leave `nil` to add a new one.
    ///   - account: account to preselect when adding.
    ///   - type: starting type when adding.
    init(transaction: Transaction? = nil, account: Account? = nil, type: TransactionType = .expense) {
        _viewModel = StateObject(wrappedValue: AddTransactionViewModel(transaction: transaction, account: account, type: type))
    }

    private let categoryColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Picker("Type", selection: $viewModel.type) {
                        Text("Expense").tag(TransactionType.expense)
                        Text("Income").tag(TransactionType.income)
                    }
                    .pickerStyle(.segmented)

                    VStack(spacing: 4) {
                        AmountField(text: $viewModel.amount, autoFocus: !viewModel.isEditing)
                        if let hint = viewModel.balanceHint {
                            Text(hint)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    categorySection

                    accountSection

                    detailsSection

                    repeatSection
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
            .primaryAction(viewModel.saveButtonTitle, isEnabled: viewModel.isFormValid) {
                if viewModel.save() { dismiss() }
            }
            .alert($viewModel.alert)
            .sheet(isPresented: $viewModel.showAddCategory) {
                AddCategoryView { viewModel.category = $0 }
            }
        }
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormSectionTitle("Category")

            LazyVGrid(columns: categoryColumns, spacing: 10) {
                ForEach(viewModel.categoryOptions, id: \.self) { name in
                    ChoiceTile(
                        title: name,
                        icon: CategoryStyle.icon(for: name),
                        isSelected: viewModel.category == name
                    ) {
                        viewModel.category = name
                    }
                }
                ChoiceTile(title: "New", icon: "plus", isSelected: false) {
                    viewModel.showAddCategory = true
                }
            }
        }
    }

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormSectionTitle("Account")
            if viewModel.hasAccounts {
                ForEach(viewModel.accounts) { account in
                    OptionRow(
                        icon: account.accountType.icon,
                        title: account.wrappedName,
                        subtitle: "\(account.accountType.title) · \(account.balance.formattedCurrency)",
                        isSelected: viewModel.selectedAccount == account,
                        tag: accountTag(for: account)
                    ) {
                        viewModel.selectedAccount = account
                    }
                }
            } else {
                Text("Add an account first")
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
            }
        }
    }

    private func accountTag(for account: Account) -> OptionTag? {
        if viewModel.isShortOfFunds(account) { return OptionTag(text: "Not enough balance", isWarning: true) }
        if account.isDefault { return OptionTag(text: "Default") }
        return nil
    }

    private var detailsSection: some View {
        FormCard("Details") {
            FormRow(icon: "calendar", title: "Date") {
                DatePill(title: "Date", date: $viewModel.date)
            }
            FormDivider()
            FormRow(icon: "text.alignleft", title: "Note") {
                TextField("Optional", text: $viewModel.note)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.sentences)
                    .frame(maxWidth: 180)
            }
        }
    }

    private var repeatSection: some View {
        FormCard("Repeat", footer: viewModel.repeatFooter) {
            FormRow(icon: "repeat", title: "Repeats") {
                Menu {
                    Picker("Repeats", selection: $viewModel.repeatFrequency) {
                        Text("Never").tag(RecurringFrequency?.none)
                        ForEach(RecurringFrequency.allCases) { frequency in
                            Text(frequency.displayName).tag(Optional(frequency))
                        }
                    }
                } label: {
                    MenuValueLabel(text: viewModel.repeatFrequency?.displayName ?? "Never")
                }
            }
            if viewModel.repeatFrequency != nil {
                FormDivider()
                FormRow(icon: "flag.checkered", title: "End date") {
                    Toggle("End date", isOn: $viewModel.hasEndDate.animation())
                        .labelsHidden()
                }
                if viewModel.hasEndDate {
                    FormDivider()
                    FormRow(icon: "calendar.badge.clock", title: "Ends on") {
                        DatePill(title: "Ends on", date: $viewModel.endDate, range: viewModel.date...)
                    }
                }
            }
        }
        .animation(.snappy, value: viewModel.repeatFrequency)
    }
}
