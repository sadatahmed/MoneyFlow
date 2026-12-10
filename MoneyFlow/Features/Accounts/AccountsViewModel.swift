//
//  AccountsViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// State for the Accounts tab: live accounts, the type filter and the balance breakdown.
@MainActor
final class AccountsViewModel: ObservableObject {
    @Published private(set) var accounts: [Account] = []
    /// `nil` shows every type.
    @Published var selectedType: AccountType?
    @Published var showingAddAccount = false
    @Published var showingTransfer = false
    @Published var showingAddTransaction = false

    private let observer: FetchedResultsObserver<Account>

    init(repository: AccountRepository = AccountRepository()) {
        observer = repository.observeAccounts()
        observer.$objects.assign(to: &$accounts)
    }

    var isEmpty: Bool { accounts.isEmpty }

    /// Everything owned minus everything owed.
    var netWorth: Double { accounts.reduce(0) { $0 + $1.balance } }

    /// Sum of positive balances.
    var assets: Double { accounts.filter { $0.balance > 0 }.reduce(0) { $0 + $1.balance } }

    /// Sum of negative balances (e.g. credit cards), as a positive number.
    var liabilities: Double { -accounts.filter { $0.balance < 0 }.reduce(0) { $0 + $1.balance } }

    /// Account types in use, for the filter chips. Hidden when there's only one.
    var accountTypes: [AccountType] {
        AccountType.allCases.filter { type in accounts.contains { $0.accountType == type } }
    }

    /// A transfer needs a source and a different destination.
    var canTransfer: Bool { accounts.count >= 2 }

    var filteredAccounts: [Account] {
        guard let selectedType else { return accounts }
        return accounts.filter { $0.accountType == selectedType }
    }

    /// Each account's share of the assets, for the donut chart. Accounts in debt are left
    /// out because a negative slice can't be drawn.
    var balanceSlices: [AccountData] {
        AccountData.slices(for: accounts.filter { $0.balance > 0 }, total: assets)
    }
}

/// One account's slice of the balance donut chart.
struct AccountData: Identifiable {
    let id = UUID()
    let name: String
    let balance: Double
    let percentage: Double

    static func slices(for accounts: [Account], total: Double) -> [AccountData] {
        return accounts
            .sorted { $0.balance > $1.balance }
            .map { account in
                let percentage = total != 0 ? (account.balance / total) * 100 : 0
                return AccountData(
                    name: account.wrappedName,
                    balance: account.balance,
                    percentage: percentage
                )
            }
    }
}
