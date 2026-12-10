//
//  AddTransferView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet for moving money between two accounts. Form state lives in `AddTransferViewModel`.
struct AddTransferView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: AddTransferViewModel

    /// - Parameter source: account to move money out of, if already known.
    init(from source: Account? = nil) {
        _viewModel = StateObject(wrappedValue: AddTransferViewModel(from: source))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 4) {
                        AmountField(text: $viewModel.amount, autoFocus: true)
                        if let hint = viewModel.validationHint {
                            Label(hint, systemImage: "exclamationmark.circle")
                                .font(.caption)
                                .foregroundStyle(AppPalette.warning)
                        }
                    }

                    ZStack {
                        VStack(spacing: 10) {
                            accountCard(title: "From", selection: $viewModel.fromAccount)
                            accountCard(title: "To", selection: $viewModel.toAccount)
                        }
                        Button {
                            withAnimation(.snappy) { viewModel.swapAccounts() }
                        } label: {
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(AppPalette.inverseInk)
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(AppPalette.ink))
                                .overlay(Circle().stroke(Color.systemGroupedBackground, lineWidth: 4))
                        }
                        .accessibilityLabel("Swap accounts")
                    }

                    FormCard("Details") {
                        FormRow(icon: "calendar", title: "Date") {
                            DatePicker("Date", selection: $viewModel.date, displayedComponents: .date)
                                .labelsHidden()
                        }
                        FormDivider()
                        FormRow(icon: "text.alignleft", title: "Note") {
                            TextField("Optional", text: $viewModel.note)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle("Transfer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .primaryAction("Transfer", isEnabled: viewModel.canTransfer) {
                if viewModel.transfer() { dismiss() }
            }
            .alert($viewModel.alert)
        }
    }

    private func accountCard(title: String, selection: Binding<Account?>) -> some View {
        Menu {
            Picker(title, selection: selection) {
                ForEach(viewModel.accounts) { account in
                    Text("\(account.wrappedName) · \(account.balance.formattedCurrency)")
                        .tag(Optional(account))
                }
            }
        } label: {
            HStack(spacing: 12) {
                IconBadge(systemName: selection.wrappedValue?.accountType.icon ?? "questionmark")
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    Text(selection.wrappedValue?.wrappedName ?? "Choose account")
                        .font(.headline)
                        .foregroundStyle(.primary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    if let account = selection.wrappedValue {
                        Text(account.balance.formattedCurrency)
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                    }
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(16)
            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }
}
