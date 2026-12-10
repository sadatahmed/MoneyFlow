//
//  TransactionsViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// State for the Transactions tab: search, filter, totals and delete.
@MainActor
final class TransactionsViewModel: ObservableObject {
    @Published private(set) var transactions: [Transaction] = []
    @Published var searchText = ""
    @Published var selectedFilter: TransactionFilter = .all
    /// The transaction whose detail sheet is open.
    @Published var selectedTransaction: Transaction?
    @Published var showingAddTransaction = false
    @Published var alert: AlertContent?

    private let repository: TransactionRepository
    private let observer: FetchedResultsObserver<Transaction>

    init(repository: TransactionRepository = TransactionRepository()) {
        self.repository = repository
        observer = repository.observeTransactions()
        observer.$objects.assign(to: &$transactions)
    }

    var isEmpty: Bool { transactions.isEmpty }

    /// Transactions matching the search text and filter.
    var visibleTransactions: [Transaction] {
        transactions
            .matching(searchText: searchText)
            .filter { selectedFilter.matches($0) }
    }

    var groupedTransactions: [(date: Date, transactions: [Transaction])] {
        visibleTransactions.groupedByDay()
    }

    /// Money in and out across what is currently shown.
    var visibleTotals: CashFlowTotals { visibleTransactions.cashFlow() }

    var resultsLabel: String {
        let count = visibleTransactions.count
        return count == 1 ? "1 transaction" : "\(count) transactions"
    }

    func delete(_ transaction: Transaction) {
        do {
            try repository.delete(transaction)
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Delete")
        }
    }
}
