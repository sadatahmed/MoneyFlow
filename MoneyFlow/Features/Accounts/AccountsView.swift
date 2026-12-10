//
//  AccountsView.swift
//  MoneyFlow
//

import SwiftUI

/// The Accounts tab: balance breakdown, quick actions and the account cards.
struct AccountsView: View {
    @StateObject private var viewModel = AccountsViewModel()

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if viewModel.isEmpty {
                        EmptyStateView(
                            title: "No Accounts Yet",
                            message: "Add your bank, mobile wallet, cash or card to start tracking your money.",
                            systemImage: "building.columns",
                            actionTitle: "Add Account",
                            action: { viewModel.showingAddAccount = true }
                        )
                        .padding(.top, 60)
                    } else {
                        BalanceCardView(
                            netWorth: viewModel.netWorth,
                            liabilities: viewModel.liabilities,
                            slices: viewModel.balanceSlices
                        )

                        QuickActionsSection(
                            canTransfer: viewModel.canTransfer,
                            onAddTransaction: { viewModel.showingAddTransaction = true },
                            onTransfer: { viewModel.showingTransfer = true },
                            onAddAccount: { viewModel.showingAddAccount = true }
                        )

                        accountsSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle("Accounts")
            .navigationDestination(for: Account.self) { account in
                AccountDetailView(account: account)
            }
            .sheet(isPresented: $viewModel.showingAddAccount) {
                AccountFormView()
            }
            .sheet(isPresented: $viewModel.showingTransfer) {
                AddTransferView()
            }
            .sheet(isPresented: $viewModel.showingAddTransaction) {
                AddTransactionView()
            }
        }
    }

    private var accountsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Your accounts", subtitle: "\(viewModel.accounts.count) total")

            if viewModel.accountTypes.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ChoiceChip(title: "All", isSelected: viewModel.selectedType == nil) {
                            viewModel.selectedType = nil
                        }
                        ForEach(viewModel.accountTypes) { type in
                            ChoiceChip(title: type.title, icon: type.icon, isSelected: viewModel.selectedType == type) {
                                viewModel.selectedType = type
                            }
                        }
                    }
                }
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(viewModel.filteredAccounts) { account in
                    NavigationLink(value: account) {
                        AccountCard(account: account)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .animation(.snappy, value: viewModel.selectedType)
        }
    }
}

#Preview {
    AccountsView()
}
