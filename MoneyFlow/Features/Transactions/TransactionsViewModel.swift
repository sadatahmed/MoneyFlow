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
    /// The first day of the month being browsed.
    @Published private(set) var month: Date = TransactionsViewModel.startOfMonth(Date())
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

    /// While searching, results come from every month and the month switcher steps aside.
    var isSearching: Bool { !searchText.trimmingCharacters(in: .whitespaces).isEmpty }

    /// "December 2026"
    var monthTitle: String { month.formatted(.dateTime.month(.wide).year()) }

    /// Go back as far as the oldest entry; forward up to this month, or later entries if any.
    var canGoBack: Bool { transactions.contains { Self.startOfMonth($0.wrappedDate) < month } }
    var canGoForward: Bool {
        month < Self.startOfMonth(Date()) || transactions.contains { Self.startOfMonth($0.wrappedDate) > month }
    }

    func previousMonth() { month = Calendar.current.date(byAdding: .month, value: -1, to: month) ?? month }
    func nextMonth() { month = Calendar.current.date(byAdding: .month, value: 1, to: month) ?? month }

    /// This month's transactions (every month while searching) matching the search text and filter.
    var visibleTransactions: [Transaction] {
        let scope = isSearching ? transactions : transactions.filter { Self.startOfMonth($0.wrappedDate) == month }
        return scope
            .matching(searchText: searchText)
            .filter { selectedFilter.matches($0) }
    }

    /// What the list shows when nothing matches.
    var emptyMessage: String {
        if isSearching { return "No results for \"\(searchText)\"" }
        if selectedFilter == .all { return "No transactions in \(monthTitle)" }
        return "No \(selectedFilter.title.lowercased()) in \(monthTitle)"
    }

    static func startOfMonth(_ date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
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
