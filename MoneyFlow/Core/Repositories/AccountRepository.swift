//
//  AccountRepository.swift
//  MoneyFlow
//

import CoreData

/// All reads and writes of `Account` objects.
final class AccountRepository {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext = PersistenceController.shared.viewContext) {
        self.context = context
    }

    /// Every account, sorted by name.
    func observeAccounts() -> FetchedResultsObserver<Account> {
        let request: NSFetchRequest<Account> = Account.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Account.name, ascending: true)]
        return FetchedResultsObserver(fetchRequest: request, context: context)
    }

    /// The first account created becomes the default, so new transactions always have one.
    @discardableResult
    func createAccount(name: String, type: AccountType, balance: Double, isDefault: Bool) throws -> Account {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ValidationError.emptyAccountName }

        let isFirst = (try? context.count(for: Account.fetchRequest())) == 0
        let account = Account(context: context)
        account.id = UUID()
        account.name = trimmed
        account.type = type.rawValue
        account.balance = balance
        account.createdAt = Date()
        setDefault(account, isDefault || isFirst)
        try context.saveOrRollback()
        return account
    }

    /// Updates the details. Changing `balance` is a correction (e.g. to match the bank), not a transaction.
    func update(_ account: Account, name: String, type: AccountType, balance: Double, isDefault: Bool) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ValidationError.emptyAccountName }
        account.name = trimmed
        account.type = type.rawValue
        account.balance = balance
        setDefault(account, isDefault)
        try context.saveOrRollback()
    }

    /// Deletes the account and its history. Transfers on other accounts are kept, because the
    /// money really did move into or out of them.
    func delete(_ account: Account) throws {
        let transactions = account.transactions?.allObjects as? [Transaction] ?? []
        for transaction in transactions {
            if let recurring = transaction.recurring {
                context.delete(recurring)
            }
            context.delete(transaction)
        }
        let wasDefault = account.isDefault
        context.delete(account)

        if wasDefault {
            let request: NSFetchRequest<Account> = Account.fetchRequest()
            request.sortDescriptors = [NSSortDescriptor(keyPath: \Account.createdAt, ascending: true)]
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "self != %@", account)
            try context.fetch(request).first?.isDefault = true
        }
        try context.saveOrRollback()
    }

    /// Only one account can be the default.
    private func setDefault(_ account: Account, _ isDefault: Bool) {
        if isDefault {
            let request: NSFetchRequest<Account> = Account.fetchRequest()
            request.predicate = NSPredicate(format: "isDefault == YES AND self != %@", account)
            (try? context.fetch(request))?.forEach { $0.isDefault = false }
        }
        account.isDefault = isDefault
    }
}
