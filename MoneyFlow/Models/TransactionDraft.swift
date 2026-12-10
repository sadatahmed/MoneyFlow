//
//  TransactionDraft.swift
//  MoneyFlow
//

import Foundation

/// The values a form collects for an income or expense, before it is saved.
struct TransactionDraft {
    /// Always positive; the sign comes from `type`.
    var amount: Double
    var type: TransactionType
    var category: String
    var note: String
    var date: Date
    var account: Account
    var recurrence: Recurrence?

    /// The amount as stored: negative for expenses, positive for income.
    var signedAmount: Double { type == .expense ? -amount : amount }
}

/// A repeating schedule for a transaction. The first occurrence is the transaction itself.
struct Recurrence {
    var frequency: RecurringFrequency
    var startDate: Date
    var endDate: Date?
}
