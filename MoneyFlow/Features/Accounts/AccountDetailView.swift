//
//  AccountDetailView.swift
//  MoneyFlow
//

import SwiftUI

/// One account's balance, this month's flow, actions and transaction history.
struct AccountDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: AccountDetailViewModel

    init(account: Account) {
        _viewModel = StateObject(wrappedValue: AccountDetailViewModel(account: account))
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 16) {
                    AccountHeaderCard(account: viewModel.account, thisMonth: viewModel.thisMonth)
                    actions
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if viewModel.hasTransactions {
                Section {
                    InlineSearchField(text: $viewModel.searchText, prompt: "Search this account")
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 10, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(TransactionFilter.allCases, id: \.self) { filter in
                                ChoiceChip(title: filter.title, isSelected: viewModel.selectedFilter == filter) {
                                    viewModel.selectedFilter = filter
                                }
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                TransactionDaySections(
                    groups: viewModel.groupedTransactions,
                    onSelect: { viewModel.selectedTransaction = $0 },
                    onDelete: viewModel.delete,
                    showsAccount: false
                )
            } else {
                Section {
                    ContentUnavailableView(
                        "No Transactions",
                        systemImage: "tray",
                        description: Text("Income, spending and transfers for this account appear here.")
                    )
                    .listRowBackground(Color.clear)
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(.compact)
        .navigationTitle(viewModel.title)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { viewModel.showingEditSheet = true }
            }
        }
        .sheet(isPresented: $viewModel.showingEditSheet, onDismiss: {
            if viewModel.isGone { dismiss() }
        }) {
            AccountFormView(account: viewModel.account)
        }
        .sheet(isPresented: $viewModel.showingTransfer) {
            AddTransferView(from: viewModel.account)
        }
        .sheet(item: $viewModel.newEntryType) { type in
            AddTransactionView(account: viewModel.account, type: type)
        }
        .sheet(item: $viewModel.selectedTransaction) { transaction in
            TransactionDetailSheet(transaction: transaction)
        }
        .alert($viewModel.alert)
    }

    private var actions: some View {
        HStack(spacing: 12) {
            QuickActionButton(title: "Income", icon: "arrow.down.left") { viewModel.newEntryType = .income }
            QuickActionButton(title: "Expense", icon: "arrow.up.right") { viewModel.newEntryType = .expense }
            QuickActionButton(title: "Transfer", icon: "arrow.left.arrow.right") { viewModel.showingTransfer = true }
        }
    }
}

extension TransactionType: Identifiable {
    var id: String { rawValue }
}
