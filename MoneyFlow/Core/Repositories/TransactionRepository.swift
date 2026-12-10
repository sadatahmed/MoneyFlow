//
//  TransactionRepository.swift
//  MoneyFlow
//

import CoreData

/// All reads and writes of `Transaction` objects, including the side effects that keep the
/// rest of the data consistent: account balances, transfer pairs and recurring schedules.
///
/// Budget spending is not stored here; `BudgetProgress` works it out from the transactions.
final class TransactionRepository {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext = PersistenceController.shared.viewContext) {
        self.context = context
    }

    /// Every transaction, newest first.
    func observeTransactions() -> FetchedResultsObserver<Transaction> {
        FetchedResultsObserver(fetchRequest: Self.allTransactionsRequest(), context: context)
    }

    /// Every active repeating schedule.
    func observeRecurringSchedules() -> FetchedResultsObserver<RecurringTransaction> {
        let request: NSFetchRequest<RecurringTransaction> = RecurringTransaction.fetchRequest()
        request.predicate = NSPredicate(format: "transaction != nil")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \RecurringTransaction.startDate, ascending: true)]
        return FetchedResultsObserver(fetchRequest: request, context: context)
    }

    func allTransactions() throws -> [Transaction] {
        try context.fetch(Self.allTransactionsRequest())
    }

    private static func allTransactionsRequest() -> NSFetchRequest<Transaction> {
        let request: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Transaction.date, ascending: false)]
        return request
    }

    // MARK: - Income & expenses

    /// Records a new income or expense and applies it to the account balance.
    /// - Throws: `TransactionError.insufficientFunds` when an expense exceeds the balance of an
    ///   account that can't go negative (every type except credit).
    @discardableResult
    func add(_ draft: TransactionDraft) throws -> Transaction {
        guard draft.amount > 0 else { throw TransactionError.invalidAmount }
        try checkFunds(for: draft, available: draft.account.balance)

        let transaction = Transaction(context: context)
        transaction.id = UUID()
        apply(draft, to: transaction)
        draft.account.balance += transaction.amount

        if let recurrence = draft.recurrence {
            let recurring = RecurringTransaction(context: context)
            recurring.id = UUID()
            recurring.lastProcessed = Date()
            apply(recurrence, to: recurring)
            recurring.transaction = transaction
        }

        try context.saveOrRollback()
        return transaction
    }

    /// Edits an existing transaction, moving its amount between accounts if needed.
    func update(_ transaction: Transaction, with draft: TransactionDraft) throws {
        guard draft.amount > 0 else { throw TransactionError.invalidAmount }
        // What the target account would hold without this transaction's current amount.
        let available = draft.account.balance - (transaction.account == draft.account ? transaction.amount : 0)
        try checkFunds(for: draft, available: available)

        // Undo the old amount on the old account, then apply the new amount to the new account.
        transaction.account?.balance -= transaction.amount
        apply(draft, to: transaction)
        draft.account.balance += transaction.amount

        if let recurrence = draft.recurrence {
            let recurring: RecurringTransaction
            if let existing = transaction.recurring {
                recurring = existing
            } else {
                recurring = RecurringTransaction(context: context)
                recurring.id = UUID()
                recurring.lastProcessed = Date()
            }
            apply(recurrence, to: recurring)
            transaction.recurring = recurring
        } else if let recurring = transaction.recurring {
            context.delete(recurring)
        }

        try context.saveOrRollback()
    }

    /// Deletes a transaction (and its recurring schedule) and gives its amount back to the account.
    /// Deleting either side of a transfer removes both sides, so neither balance is left wrong.
    /// Deleting money moved to or from a goal also removes it from the goal.
    func delete(_ transaction: Transaction) throws {
        if transaction.isGoalEntry {
            GoalRepository(context: context).deleteEntries(forTransaction: transaction)
        } else if transaction.isTransferEntry, let counterpart = transferCounterpart(of: transaction) {
            remove(counterpart)
        }
        remove(transaction)
        try context.saveOrRollback()
    }

    /// Stops a schedule. Entries already recorded are kept.
    func stopRepeating(_ recurring: RecurringTransaction) throws {
        recurring.transaction?.isRecurring = false
        context.delete(recurring)
        try context.saveOrRollback()
    }

    // MARK: - Transfers

    /// Moves money between two of the user's accounts. Recorded as two "transfer"
    /// transactions so each account's history shows its side of the move.
    func transfer(amount: Double, from source: Account, to destination: Account, date: Date, note: String) throws {
        guard amount > 0 else { throw TransactionError.invalidAmount }
        guard source != destination else { throw TransactionError.sameAccount }
        guard source.accountType.allowsNegativeBalance || source.balance >= amount else {
            throw TransactionError.insufficientFunds(balance: source.balance, amount: amount)
        }

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffix = trimmedNote.isEmpty ? "" : ": \(trimmedNote)"

        let withdrawal = Transaction(context: context)
        withdrawal.id = UUID()
        withdrawal.amount = -amount
        withdrawal.category = TransactionType.transferCategory
        withdrawal.date = date
        withdrawal.note = "Transfer to \(destination.wrappedName)\(suffix)"
        withdrawal.type = TransactionType.transfer.rawValue
        withdrawal.account = source
        source.balance -= amount

        let deposit = Transaction(context: context)
        deposit.id = UUID()
        deposit.amount = amount
        deposit.category = TransactionType.transferCategory
        deposit.date = date
        deposit.note = "Transfer from \(source.wrappedName)\(suffix)"
        deposit.type = TransactionType.transfer.rawValue
        deposit.account = destination
        destination.balance += amount

        try context.saveOrRollback()
    }

    // MARK: - Recurring

    /// Records every repeat that has fallen due since the schedule was last checked.
    /// Called on launch and whenever the app returns to the foreground.
    /// Repeats are always recorded, even if they take an account below zero, because the real
    /// bill or salary happened either way.
    @discardableResult
    func postDueRecurringTransactions(asOf now: Date = Date(), calendar: Calendar = .current) throws -> Int {
        let request: NSFetchRequest<RecurringTransaction> = RecurringTransaction.fetchRequest()
        request.predicate = NSPredicate(format: "transaction != nil")
        var posted = 0

        for recurring in try context.fetch(request) {
            guard let template = recurring.transaction, let account = template.account else { continue }
            let lastChecked = recurring.lastProcessed ?? recurring.anchorDate

            for date in recurring.dueDates(after: lastChecked, through: now, calendar: calendar) {
                let entry = Transaction(context: context)
                entry.id = UUID()
                entry.amount = template.amount
                entry.category = template.category
                entry.note = template.note
                entry.type = template.type
                entry.date = date
                entry.account = account
                entry.isRecurring = false
                account.balance += template.amount
                posted += 1
            }
            recurring.lastProcessed = now
        }

        try context.saveOrRollback()
        return posted
    }

    // MARK: - Helpers

    private func checkFunds(for draft: TransactionDraft, available: Double) throws {
        guard draft.type == .expense, !draft.account.accountType.allowsNegativeBalance else { return }
        if available < draft.amount {
            throw TransactionError.insufficientFunds(balance: available, amount: draft.amount)
        }
    }

    private func remove(_ transaction: Transaction) {
        transaction.account?.balance -= transaction.amount
        if let recurring = transaction.recurring {
            context.delete(recurring)
        }
        context.delete(transaction)
    }

    /// The other half of a transfer: same date, opposite amount, a different account.
    private func transferCounterpart(of transaction: Transaction) -> Transaction? {
        guard let date = transaction.date else { return nil }
        let request: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        request.predicate = NSPredicate(
            format: "self != %@ AND date == %@ AND amount == %lf AND (type == %@ OR category == %@)",
            transaction, date as NSDate, -transaction.amount,
            TransactionType.transfer.rawValue, TransactionType.transferCategory
        )
        return (try? context.fetch(request))?.first { $0.account != transaction.account }
    }

    private func apply(_ draft: TransactionDraft, to transaction: Transaction) {
        transaction.amount = draft.signedAmount
        transaction.category = draft.category
        transaction.date = draft.date
        transaction.note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        transaction.type = draft.type.rawValue
        transaction.account = draft.account
        transaction.isRecurring = draft.recurrence != nil
    }

    private func apply(_ recurrence: Recurrence, to recurring: RecurringTransaction) {
        recurring.frequency = recurrence.frequency.rawValue
        recurring.startDate = recurrence.startDate
        recurring.endDate = recurrence.endDate
    }
}
