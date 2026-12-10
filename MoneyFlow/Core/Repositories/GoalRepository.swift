//
//  GoalRepository.swift
//  MoneyFlow
//

import CoreData

/// Savings goals and the money put into or taken out of them.
///
/// Each move can optionally come from (or go back to) an account. When it does, a "Goal Saving"
/// or "Goal Withdrawal" transaction moves that account's balance and shows in Transactions; the
/// goal entry keeps the transaction's id so the two are always removed together.
final class GoalRepository {
    static let alreadySavedNote = "Already saved"

    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext = PersistenceController.shared.viewContext) {
        self.context = context
    }

    /// Every goal, soonest target first.
    func observeGoals() -> FetchedResultsObserver<Goal> {
        let request: NSFetchRequest<Goal> = Goal.fetchRequest()
        request.sortDescriptors = [
            NSSortDescriptor(keyPath: \Goal.targetDate, ascending: true),
            NSSortDescriptor(keyPath: \Goal.name, ascending: true)
        ]
        request.relationshipKeyPathsForPrefetching = ["entries"]
        return FetchedResultsObserver(fetchRequest: request, context: context)
    }

    /// Every goal entry, so screens refresh when money moves in or out of a goal.
    func observeEntries() -> FetchedResultsObserver<GoalEntry> {
        let request: NSFetchRequest<GoalEntry> = GoalEntry.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \GoalEntry.date, ascending: false)]
        return FetchedResultsObserver(fetchRequest: request, context: context)
    }

    /// Creates a goal. `alreadySaved` (money put aside before using the app) starts it off, without touching any account.
    @discardableResult
    func create(name: String, iconKey: String, target: Double, targetDate: Date, alreadySaved: Double) throws -> Goal {
        try validate(name: name, target: target)
        let goal = Goal(context: context)
        goal.id = UUID()
        goal.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        goal.iconKey = iconKey
        goal.target = target
        goal.targetDate = targetDate
        goal.createdAt = Date()
        if alreadySaved > 0 {
            addEntry(to: goal, amount: alreadySaved, date: Date(), note: Self.alreadySavedNote, account: nil, transaction: nil)
        }
        try context.saveOrRollback()
        return goal
    }

    /// Edits a goal. A new name is also written into its transactions, so Transactions shows the new name.
    func update(_ goal: Goal, name: String, iconKey: String, target: Double, targetDate: Date) throws {
        try validate(name: name, target: target)
        let newName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if newName != goal.wrappedName {
            for entry in goal.entryList {
                transaction(withID: entry.transactionID)?.note = Self.transactionNote(goalName: newName, note: entry.wrappedNote)
            }
        }
        goal.name = newName
        goal.iconKey = iconKey
        goal.target = target
        goal.targetDate = targetDate
        try context.saveOrRollback()
    }

    /// Puts money into a goal. With an account, the money leaves that account (and accounts that
    /// can't go below zero must have enough); without one, only the goal's total goes up.
    func addMoney(to goal: Goal, amount: Double, date: Date, note: String, from account: Account?) throws {
        guard amount > 0 else { throw TransactionError.invalidAmount }
        var transaction: Transaction?
        if let account {
            guard account.accountType.allowsNegativeBalance || account.balance >= amount else {
                throw TransactionError.insufficientFunds(balance: account.balance, amount: amount)
            }
            transaction = record(-amount, category: TransactionType.goalSavingCategory, goal: goal, note: note, date: date, account: account)
        }
        addEntry(to: goal, amount: amount, date: date, note: note, account: account, transaction: transaction)
        try context.saveOrRollback()
    }

    /// Takes money out of a goal; with an account, it goes back into that account.
    func takeOut(of goal: Goal, amount: Double, date: Date, note: String, to account: Account?) throws {
        guard amount > 0 else { throw TransactionError.invalidAmount }
        let saved = max(0, goal.entryList.reduce(0) { $0 + $1.amount })
        guard amount <= saved + 0.005 else { throw GoalError.notEnoughSaved(saved: saved) }
        var transaction: Transaction?
        if let account {
            transaction = record(amount, category: TransactionType.goalWithdrawalCategory, goal: goal, note: note, date: date, account: account)
        }
        addEntry(to: goal, amount: -amount, date: date, note: note, account: account, transaction: transaction)
        try context.saveOrRollback()
    }

    /// Removes one entry from a goal's history; if it moved an account's money, that's undone too.
    func deleteEntry(_ entry: GoalEntry) throws {
        if let transaction = transaction(withID: entry.transactionID) {
            transaction.account?.balance -= transaction.amount
            context.delete(transaction)
        }
        context.delete(entry)
        try context.saveOrRollback()
    }

    /// How deleting a goal would change account balances.
    func deletePreview(for goal: Goal) -> GoalDeletePreview {
        var refunds: [(name: String, amount: Double)] = []
        var removed = 0.0
        for entry in goal.entryList.sorted(by: { $0.wrappedDate < $1.wrappedDate }) {
            if let transaction = transaction(withID: entry.transactionID), let account = transaction.account {
                let name = account.wrappedName
                if let index = refunds.firstIndex(where: { $0.name == name }) {
                    refunds[index].amount -= transaction.amount
                } else {
                    refunds.append((name, -transaction.amount))
                }
            } else {
                removed += entry.amount
            }
        }
        return GoalDeletePreview(refunds: refunds.filter { $0.amount != 0 }, removed: max(0, removed))
    }

    /// Deletes a goal. Money that came from accounts goes back to them; the rest disappears with the goal.
    func delete(_ goal: Goal) throws {
        for entry in goal.entryList {
            if let transaction = transaction(withID: entry.transactionID) {
                transaction.account?.balance -= transaction.amount
                context.delete(transaction)
            }
        }
        context.delete(goal) // Entries go with it (cascade).
        try context.saveOrRollback()
    }

    /// Called when a "Goal Saving" / "Goal Withdrawal" transaction is deleted from Transactions:
    /// its goal entry goes too, so the goal and the account stay in step.
    func deleteEntries(forTransaction transaction: Transaction) {
        guard let id = transaction.id else { return }
        let request: NSFetchRequest<GoalEntry> = GoalEntry.fetchRequest()
        request.predicate = NSPredicate(format: "transactionID == %@", id as CVarArg)
        (try? context.fetch(request))?.forEach(context.delete)
    }

    func account(withID id: UUID?) -> Account? {
        guard let id else { return nil }
        let request: NSFetchRequest<Account> = Account.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    // MARK: - Helpers

    private func transaction(withID id: UUID?) -> Transaction? {
        guard let id else { return nil }
        let request: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    private func record(_ amount: Double, category: String, goal: Goal, note: String, date: Date, account: Account) -> Transaction {
        let transaction = Transaction(context: context)
        transaction.id = UUID()
        transaction.amount = amount
        transaction.category = category
        transaction.date = date
        transaction.note = Self.transactionNote(goalName: goal.wrappedName, note: note)
        transaction.type = TransactionType.transfer.rawValue
        transaction.account = account
        transaction.isRecurring = false
        account.balance += amount
        return transaction
    }

    private func addEntry(to goal: Goal, amount: Double, date: Date, note: String, account: Account?, transaction: Transaction?) {
        let entry = GoalEntry(context: context)
        entry.id = UUID()
        entry.amount = amount
        entry.date = date
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.accountID = account?.id
        entry.transactionID = transaction?.id
        entry.goal = goal
    }

    private func validate(name: String, target: Double) throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw GoalError.emptyName }
        guard target > 0 else { throw GoalError.invalidTarget }
    }

    /// A goal transaction's note: the goal's name, then the person's own note ("Japan trip: flights").
    static func transactionNote(goalName: String, note: String) -> String {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? goalName : "\(goalName): \(trimmed)"
    }
}
