//
//  DashboardViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// State for the Dashboard tab: live transactions and accounts, plus the figures derived from them.
@MainActor
final class DashboardViewModel: ObservableObject {
    @Published private(set) var transactions: [Transaction] = []
    @Published private(set) var accounts: [Account] = []
    @Published var flowPeriod: FlowPeriod = .week
    @Published var showingAddTransaction = false

    private let transactionsObserver: FetchedResultsObserver<Transaction>
    private let accountsObserver: FetchedResultsObserver<Account>

    init(
        transactionRepository: TransactionRepository = TransactionRepository(),
        accountRepository: AccountRepository = AccountRepository()
    ) {
        transactionsObserver = transactionRepository.observeTransactions()
        accountsObserver = accountRepository.observeAccounts()
        transactionsObserver.$objects.assign(to: &$transactions)
        accountsObserver.$objects.assign(to: &$accounts)
    }

    /// Every figure the dashboard cards show.
    var stats: DashboardStats {
        DashboardStats(transactions: transactions, accounts: accounts)
    }

    var recentTransactions: [Transaction] {
        Array(transactions.prefix(4))
    }

    var transactionsGroupedByDay: [(date: Date, transactions: [Transaction])] {
        transactions.groupedByDay()
    }
}
