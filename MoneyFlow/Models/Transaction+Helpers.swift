//
//  Transaction+Helpers.swift
//  MoneyFlow
//

import Foundation

/// Non-optional accessors and derived values for the Core Data `Transaction` entity.
extension Transaction {
    var wrappedDate: Date { date ?? Date() }
    var wrappedCategory: String { category ?? "Uncategorized" }
    var wrappedNote: String { note ?? "" }

    /// Transfers move money between the user's own accounts and are not income or spending.
    var isTransferEntry: Bool {
        type == TransactionType.transfer.rawValue || category == TransactionType.transferCategory
    }

    /// Money moved between an account and a savings goal (one-sided, unlike a transfer).
    var isGoalEntry: Bool {
        type == TransactionType.transfer.rawValue
            && (category == TransactionType.goalSavingCategory || category == TransactionType.goalWithdrawalCategory)
    }

    /// The stored type, falling back to the amount's sign for old records without one.
    var transactionType: TransactionType {
        if isTransferEntry { return .transfer }
        if let type, let value = TransactionType(rawValue: type) { return value }
        return amount >= 0 ? .income : .expense
    }

    // MARK: Row text — how a transaction reads in lists.

    /// For a transfer: (from, to, the user's own note). Transfers store "Transfer to City Bank: rent"
    /// on the sending side and "Transfer from Hand Cash: rent" on the receiving side.
    private var transferParts: (from: String, to: String, note: String)? {
        guard isTransferEntry, !isGoalEntry else { return nil }
        let own = account?.wrappedName ?? "Account"
        let note = wrappedNote
        let toPrefix = "Transfer to ", fromPrefix = "Transfer from "
        let outgoing: Bool
        let rest: String
        if note.hasPrefix(toPrefix) {
            outgoing = true
            rest = String(note.dropFirst(toPrefix.count))
        } else if note.hasPrefix(fromPrefix) {
            outgoing = false
            rest = String(note.dropFirst(fromPrefix.count))
        } else {
            return (own, own, note)
        }
        let pieces = rest.components(separatedBy: ": ")
        let other = pieces.first ?? ""
        let userNote = pieces.count > 1 ? pieces.dropFirst().joined(separator: ": ") : ""
        return outgoing ? (own, other, userNote) : (other, own, userNote)
    }

    /// Bold title in lists: always the category ("Transfer" for transfers, "Goal Saving" for goals).
    var rowTitle: String {
        if isGoalEntry { return wrappedCategory }
        if isTransferEntry { return TransactionType.transferCategory }
        let category = wrappedCategory
        return category.isEmpty ? "Other" : category
    }

    /// Second line in lists: the person's own note, or `nil` when there isn't one.
    var rowNote: String? {
        if let parts = transferParts { return parts.note.isEmpty ? nil : parts.note }
        let note = wrappedNote
        return note.isEmpty ? nil : note
    }

    /// The account tag: the account's name, or "From → To" for a transfer between accounts.
    var accountTag: String? {
        if let parts = transferParts { return "\(parts.from) → \(parts.to)" }
        return account?.name
    }

    /// A transfer between two of the user's accounts (not a goal deposit).
    var isAccountTransfer: Bool { isTransferEntry && !isGoalEntry }

    /// "1:40 pm"
    var timeText: String { wrappedDate.formatted(date: .omitted, time: .shortened).lowercased() }

    /// "+৳400.00" for income, "-৳1,300.00" for spending.
    var signedAmountText: String {
        let formatted = amount.formattedCurrency
        return amount > 0 && !isTransferEntry ? "+" + formatted : formatted
    }
}

/// Money in and out over a set of transactions. Transfers are left out.
struct CashFlowTotals {
    var income: Double = 0
    /// Positive number.
    var expense: Double = 0
    var net: Double { income - expense }
}

extension Sequence where Element == Transaction {
    /// Groups transactions by calendar day, newest day first, newest transaction first within a day.
    func groupedByDay(calendar: Calendar = .current) -> [(date: Date, transactions: [Transaction])] {
        Dictionary(grouping: self) { calendar.startOfDay(for: $0.wrappedDate) }
            .map { (date: $0.key, transactions: $0.value.sorted { $0.wrappedDate > $1.wrappedDate }) }
            .sorted { $0.date > $1.date }
    }

    /// Transactions whose category, note or account contains `text` (case-insensitive).
    /// Empty text matches all.
    func matching(searchText text: String) -> [Transaction] {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return Array(self) }
        return filter {
            $0.wrappedCategory.localizedCaseInsensitiveContains(query)
                || $0.wrappedNote.localizedCaseInsensitiveContains(query)
                || ($0.account?.name ?? "").localizedCaseInsensitiveContains(query)
        }
    }

    /// Income and spending, optionally limited to `interval`.
    func cashFlow(in interval: DateInterval? = nil) -> CashFlowTotals {
        reduce(into: CashFlowTotals()) { totals, transaction in
            guard !transaction.isTransferEntry else { return }
            if let interval, !interval.contains(transaction.wrappedDate) { return }
            if transaction.amount >= 0 {
                totals.income += transaction.amount
            } else {
                totals.expense += -transaction.amount
            }
        }
    }
}
