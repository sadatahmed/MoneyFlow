//
//  AccountDetailViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// State for one account's screen: this month's flow and its transaction history.
@MainActor
final class AccountDetailViewModel: ObservableObject {
    let account: Account

    @Published var searchText = ""
    @Published var selectedFilter: TransactionFilter = .all
    @Published var selectedTransaction: Transaction?
    @Published var showingEditSheet = false
    @Published var showingTransfer = false
    @Published var newEntryType: TransactionType?
    @Published var alert: AlertContent?

    private let repository: TransactionRepository
    private var accountChanges: AnyCancellable?

    init(account: Account, repository: TransactionRepository = TransactionRepository()) {
        self.account = account
        self.repository = repository
        // Re-render when the account (its balance, name or transactions) changes.
        accountChanges = account.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    var title: String { account.wrappedName }

    /// `true` once the account is deleted from the edit sheet, so the screen can close.
    var isGone: Bool { account.isDeleted || account.managedObjectContext == nil }

    private var allTransactions: [Transaction] {
        account.transactions?.allObjects as? [Transaction] ?? []
    }

    var hasTransactions: Bool { !allTransactions.isEmpty }

    /// Income and spending on this account in the current calendar month.
    var thisMonth: CashFlowTotals {
        allTransactions.cashFlow(in: Calendar.current.dateInterval(of: .month, for: Date()))
    }

    /// The account's transactions matching search and filter, grouped by day.
    var groupedTransactions: [(date: Date, transactions: [Transaction])] {
        allTransactions
            .matching(searchText: searchText)
            .filter { selectedFilter.matches($0) }
            .groupedByDay()
    }

    func delete(_ transaction: Transaction) {
        do {
            try repository.delete(transaction)
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Delete")
        }
    }
}
