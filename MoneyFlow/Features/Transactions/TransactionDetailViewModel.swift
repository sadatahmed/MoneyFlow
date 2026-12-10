//
//  TransactionDetailViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// State and actions for one transaction's detail sheet.
@MainActor
final class TransactionDetailViewModel: ObservableObject {
    let transaction: Transaction

    @Published var showingEdit = false
    @Published var showingDeleteConfirmation = false
    @Published var alert: AlertContent?

    private let repository: TransactionRepository
    private var transactionChanges: AnyCancellable?

    init(transaction: Transaction, repository: TransactionRepository = TransactionRepository()) {
        self.transaction = transaction
        self.repository = repository
        transactionChanges = transaction.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    /// Transfers are edited by deleting and re-entering them, so both sides stay matched.
    var canEdit: Bool { !transaction.isTransferEntry }

    var typeTitle: String { transaction.transactionType.title }

    var repeatSummary: String? {
        guard let recurring = transaction.recurring else { return nil }
        return recurring.wrappedFrequency.displayName
    }

    var nextRepeat: Date? { transaction.recurring?.nextOccurrence() }

    var deleteMessage: String {
        let accountName = transaction.account?.wrappedName ?? "the account"
        let goalName = transaction.wrappedNote.components(separatedBy: ": ").first ?? "the goal"
        if transaction.isGoalEntry && transaction.amount < 0 {
            return "\((-transaction.amount).formattedCurrency) goes back to \(accountName) and comes off the goal \"\(goalName)\"."
        }
        if transaction.isGoalEntry {
            return "\(transaction.amount.formattedCurrency) comes off \(accountName) and goes back into the goal \"\(goalName)\"."
        }
        if transaction.isTransferEntry {
            return "Both sides of this transfer will be removed and the account balances restored."
        }
        if transaction.recurring != nil {
            return "This also stops future repeats. Entries already recorded are kept."
        }
        return "The amount will be returned to \(transaction.account?.wrappedName ?? "the account")."
    }

    /// Returns `true` when deleted and the sheet can close.
    func delete() -> Bool {
        do {
            try repository.delete(transaction)
            return true
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Delete")
            return false
        }
    }
}
