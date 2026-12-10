//
//  AccountsView.swift
//  MoneyFlow
//

import SwiftUI

/// The Accounts tab: balance breakdown, quick actions and the account cards.
/// The Accounts tab: net worth with a small donut, the actions bar, then every account grouped by
/// type. Each account's share bar uses the grey of its donut slice. Matches the Android app.
struct AccountsView: View {
    @StateObject private var viewModel = AccountsViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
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
                        let slices = viewModel.balanceSlices
                        NetWorthCard(
                            netWorth: viewModel.netWorth,
                            liabilities: viewModel.liabilities,
                            accountCount: viewModel.accounts.count,
                            slices: slices
                        )

                        QuickActionsSection(
                            canTransfer: viewModel.canTransfer,
                            slices: slices,
                            onTransfer: { viewModel.showingTransfer = true },
                            onAddAccount: { viewModel.showingAddAccount = true }
                        )

                        Text("Your accounts")
                            .font(.system(.title3, design: .rounded, weight: .bold))
                            .padding(.top, 4)
                            .padding(.leading, 4)

                        ForEach(viewModel.groups) { group in
                            AccountGroupSection(group: group, sliceCount: slices.count)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .animation(.snappy, value: viewModel.accounts.count)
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
        }
    }
}

#Preview {
    AccountsView()
}
