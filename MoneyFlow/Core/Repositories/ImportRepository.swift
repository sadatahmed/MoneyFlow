//
//  ImportRepository.swift
//  MoneyFlow
//

import CoreData

/// Turns rows read from a CSV file into transactions, creating any accounts and categories the
/// file names. Everything is saved at once, so an import either fully happens or leaves the app
/// untouched.
final class ImportRepository {
    /// Account created when the app has none and the file doesn't name one.
    static let fallbackAccountName = "Imported"
    private static let fallbackCategory = "Other"

    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext = PersistenceController.shared.viewContext) {
        self.context = context
    }

    /// Works out what importing `parsed` would do, without saving anything.
    func preview(_ parsed: ParsedCSV) throws -> ImportPreview {
        let accounts = try context.fetch(NSFetchRequest<Account>(entityName: "Account"))
        let fallback = Self.fallbackAccountName(accounts)

        // Rows already in the app are skipped, so importing the same file twice is harmless.
        // Counted per match so two identical coffees on one day still import if only one exists.
        var existing: [String: Int] = [:]
        for transaction in try context.fetch(NSFetchRequest<Transaction>(entityName: "Transaction")) {
            let key = Self.fingerprint(
                date: transaction.wrappedDate,
                account: transaction.account?.name ?? "",
                amount: transaction.amount,
                category: transaction.wrappedCategory,
                note: transaction.wrappedNote
            )
            existing[key, default: 0] += 1
        }

        var fresh: [ImportRow] = []
        var duplicates = 0
        for row in parsed.rows {
            let resolved = Self.resolved(row, fallbackAccount: fallback)
            let key = Self.fingerprint(date: resolved.date, account: resolved.account, amount: resolved.signedAmount, category: resolved.category, note: resolved.note)
            if let left = existing[key], left > 0 {
                existing[key] = left - 1
                duplicates += 1
            } else {
                fresh.append(row)
            }
        }

        let knownAccounts = Set(accounts.map { ($0.name ?? "").lowercased() })
        var seenAccounts = Set<String>()
        let newAccounts = fresh.map { $0.account.isEmpty ? fallback : $0.account }.filter { name in
            let key = name.lowercased()
            guard !knownAccounts.contains(key), !seenAccounts.contains(key) else { return false }
            seenAccounts.insert(key)
            return true
        }

        let knownCategories = Set(try context.fetch(NSFetchRequest<Category>(entityName: "Category")).map { ($0.name ?? "").lowercased() })
        var seenCategories = Set<String>()
        let newCategories = fresh
            .filter { $0.type != .transfer && !$0.category.isEmpty }
            .map(\.category)
            .filter { name in
                let key = name.lowercased()
                guard !knownCategories.contains(key), !CategoryRepository.isBuiltIn(name), !seenCategories.contains(key) else { return false }
                seenCategories.insert(key)
                return true
            }

        let dates = fresh.map(\.date)
        return ImportPreview(
            rows: fresh,
            duplicateCount: duplicates,
            problems: parsed.problems,
            newAccounts: newAccounts,
            newCategories: newCategories,
            fallbackAccount: fallback,
            income: fresh.filter { $0.type == .income }.reduce(0) { $0 + $1.signedAmount },
            expenses: fresh.filter { $0.type == .expense }.reduce(0) { $0 - $1.signedAmount },
            firstDate: dates.min(),
            lastDate: dates.max(),
            currencies: parsed.currencies
        )
    }

    /// Saves the preview's rows. With `adjustBalances`, each row moves its account's balance the
    /// same way adding it by hand would; turn it off when the balances already include them.
    /// Returns how many transactions were added.
    @discardableResult
    func importRows(of preview: ImportPreview, adjustBalances: Bool) throws -> Int {
        let accounts = try context.fetch(NSFetchRequest<Account>(entityName: "Account"))
        var byName = Dictionary(accounts.map { (($0.name ?? "").lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        let hasDefault = accounts.contains(where: \.isDefault)
        let now = Date()

        func account(named name: String) -> Account {
            if let existing = byName[name.lowercased()] { return existing }
            let created = Account(context: context)
            created.id = UUID()
            created.name = name
            created.type = Self.guessAccountType(name).rawValue
            created.balance = 0
            // The first account the app ever has becomes the default, as when adding one by hand.
            created.isDefault = !hasDefault && byName.isEmpty
            created.createdAt = now
            byName[name.lowercased()] = created
            return created
        }

        for name in preview.newCategories {
            let category = Category(context: context)
            category.id = UUID()
            category.name = name
            category.createdAt = now
        }

        for row in preview.rows {
            let resolved = Self.resolved(row, fallbackAccount: preview.fallbackAccount)
            let target = account(named: resolved.account)
            let transaction = Transaction(context: context)
            transaction.id = UUID()
            transaction.amount = resolved.signedAmount
            transaction.category = resolved.category
            transaction.date = resolved.date
            transaction.note = resolved.note
            transaction.type = resolved.type.rawValue
            transaction.account = target
            transaction.isRecurring = false
            if adjustBalances { target.balance += resolved.signedAmount }
        }

        try context.saveOrRollback()
        return preview.rows.count
    }

    // MARK: - Helpers

    /// Fills in the account and category a row leaves blank.
    static func resolved(_ row: ImportRow, fallbackAccount: String) -> ImportRow {
        var copy = row
        if copy.account.isEmpty { copy.account = fallbackAccount }
        if row.type == .transfer {
            copy.category = TransactionType.transferCategory
        } else if copy.category.isEmpty {
            copy.category = fallbackCategory
        }
        return copy
    }

    private static func fallbackAccountName(_ accounts: [Account]) -> String {
        (accounts.first(where: \.isDefault) ?? accounts.first)?.name ?? fallbackAccountName
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static func fingerprint(date: Date, account: String, amount: Double, category: String, note: String) -> String {
        [
            dayFormatter.string(from: date),
            account.lowercased(),
            String(Int((amount * 100).rounded())),
            category.trimmingCharacters(in: .whitespaces).lowercased(),
            note.trimmingCharacters(in: .whitespaces).lowercased()
        ].joined(separator: "|")
    }

    private static func guessAccountType(_ name: String) -> AccountType {
        let n = name.lowercased()
        if n.contains("cash") || n.contains("wallet") { return .cash }
        if n.contains("credit") || n.contains("card") || n.contains("visa") || n.contains("master") { return .credit }
        if n.contains("saving") { return .savings }
        if n.contains("invest") || n.contains("stock") || n.contains("broker") { return .investment }
        return .checking
    }
}
