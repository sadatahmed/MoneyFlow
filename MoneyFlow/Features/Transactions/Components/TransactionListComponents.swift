//
//  TransactionListComponents.swift
//  MoneyFlow
//

import SwiftUI

/// Day-grouped sections of transactions, for use inside a `List`.
/// Tapping a row calls `onSelect`; swipe-to-delete is offered when `onDelete` is given.
struct TransactionDaySections: View {
    let groups: [(date: Date, transactions: [Transaction])]
    let onSelect: (Transaction) -> Void
    var onDelete: ((Transaction) -> Void)?
    /// Off on an account's own screen (see `TransactionRow.showsAccount`).
    var showsAccount = true

    var body: some View {
        ForEach(groups, id: \.date) { group in
            Section {
                ForEach(group.transactions) { transaction in
                    Button { onSelect(transaction) } label: {
                        TransactionRow(transaction: transaction, showsDate: false, showsAccount: showsAccount)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        if let onDelete {
                            Button(role: .destructive) { onDelete(transaction) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            } header: {
                DayHeader(date: group.date, transactions: group.transactions)
            }
        }
    }
}

/// Section header: the day, and that day's net cash flow.
struct DayHeader: View {
    let date: Date
    let transactions: [Transaction]

    var body: some View {
        let net = transactions.cashFlow().net
        HStack {
            Text(RelativeDay.label(for: date))
            Spacer()
            if net != 0 {
                Text((net > 0 ? "+" : "") + net.formattedCurrency)
                    .monospacedDigit()
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
        .textCase(nil)
    }
}

/// A full-screen list of transactions grouped by day, with details on tap.
/// Used by the Dashboard's "See all" screen.
struct TransactionsListView: View {
    let transactions: [(date: Date, transactions: [Transaction])]
    @State private var selected: Transaction?

    var body: some View {
        List {
            TransactionDaySections(groups: transactions) { selected = $0 }
        }
        .listStyle(.insetGrouped)
        .overlay {
            if transactions.isEmpty {
                ContentUnavailableView("No Transactions", systemImage: "tray", description: Text("Transactions you add appear here."))
            }
        }
        .sheet(item: $selected) { TransactionDetailSheet(transaction: $0) }
    }
}
