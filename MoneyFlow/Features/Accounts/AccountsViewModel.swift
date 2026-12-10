//
//  AccountsViewModel.swift
//  MoneyFlow
//

import Combine
import CoreData

/// State for the Accounts tab: live accounts, the type filter and the balance breakdown.
@MainActor
final class AccountsViewModel: ObservableObject {
    @Published private(set) var accounts: [Account] = []
    @Published var showingAddAccount = false
    @Published var showingTransfer = false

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

    /// A transfer needs a source and a different destination.
    var canTransfer: Bool { accounts.count >= 2 }

    /// Accounts grouped by type (in the order types are offered), largest balance first within a group.
    var groups: [AccountGroup] {
        let sliceOrder = accounts.filter { $0.balance > 0 }.sorted { $0.balance > $1.balance }.map(\.objectID)
        let assets = assets
        return AccountType.allCases.compactMap { type in
            let members = accounts.filter { $0.accountType == type }.sorted { $0.balance > $1.balance }
            guard !members.isEmpty else { return nil }
            return AccountGroup(
                type: type,
                total: members.reduce(0) { $0 + $1.balance },
                items: members.map { account in
                    AccountItem(
                        account: account,
                        share: assets > 0 && account.balance > 0 ? account.balance / assets : 0,
                        sliceIndex: sliceOrder.firstIndex(of: account.objectID)
                    )
                }
            )
        }
    }

    /// Each account's share of the assets, for the donut chart. Accounts in debt are left
    /// out because a negative slice can't be drawn.
    var balanceSlices: [AccountData] {
        AccountData.slices(for: accounts.filter { $0.balance > 0 }, total: assets)
    }
}

/// One account's slice of the balance donut chart.
/// One account in the list, with its share of everything owned.
struct AccountItem: Identifiable {
    let account: Account
    /// Share of the assets (0...1); 0 for empty or owed accounts.
    let share: Double
    /// Position of this account's slice in the donut (largest balance first), so its share bar
    /// uses the same grey. `nil` when it has no slice.
    let sliceIndex: Int?
    var id: NSManagedObjectID { account.objectID }
}

/// Every account of one type, with their combined balance.
struct AccountGroup: Identifiable {
    let type: AccountType
    let total: Double
    let items: [AccountItem]
    var id: AccountType { type }
}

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
