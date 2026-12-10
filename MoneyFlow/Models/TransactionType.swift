//
//  TransactionType.swift
//  MoneyFlow
//

import Foundation

/// The kind of money movement a `Transaction` records. Stored in `Transaction.type`.
enum TransactionType: String, CaseIterable {
    case expense
    case income
    /// A move between two of the user's own accounts. Not income or spending.
    case transfer

    /// Category name given to both sides of a transfer.
    static let transferCategory = "Transfer"

    /// Categories of the transaction recorded when money moves between an account and a
    /// savings goal. Stored as transfers, so they never count as income or spending.
    static let goalSavingCategory = "Goal Saving"
    static let goalWithdrawalCategory = "Goal Withdrawal"

    var title: String { rawValue.capitalized }
}

/// How often a recurring transaction repeats. Stored in `RecurringTransaction.frequency`.
enum RecurringFrequency: String, CaseIterable, Identifiable {
    case daily
    case weekly
    case monthly
    case yearly

    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }

    var calendarComponent: Calendar.Component {
        switch self {
        case .daily: return .day
        case .weekly: return .weekOfYear
        case .monthly: return .month
        case .yearly: return .year
        }
    }

    /// The `count`-th repeat after `start`. Counting from the start (rather than adding one
    /// period at a time) keeps month-end dates stable: 31 Jan → 28 Feb → 31 Mar.
    func occurrence(_ count: Int, after start: Date, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: calendarComponent, value: count, to: start)
    }
}

/// Filter options for transaction lists.
enum TransactionFilter: String, CaseIterable {
    case all, income, expense, transfer

    var title: String { rawValue.capitalized }

    func matches(_ transaction: Transaction) -> Bool {
        switch self {
        case .all: return true
        case .income: return transaction.transactionType == .income
        case .expense: return transaction.transactionType == .expense
        case .transfer: return transaction.isTransferEntry
        }
    }
}
