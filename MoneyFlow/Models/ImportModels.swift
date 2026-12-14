//
//  ImportModels.swift
//  MoneyFlow
//

import Foundation

/// One transaction read from a CSV file, before it is matched to accounts and categories.
struct ImportRow {
    /// Line in the file (1 = header), so problems can point at the right row.
    let line: Int
    let date: Date
    let type: TransactionType
    /// Negative for money out, like stored transactions.
    let signedAmount: Double
    /// Empty when the file has no category; the importer fills in a sensible one.
    var category: String
    /// Empty when the file has no account; the importer uses the default account.
    var account: String
    let note: String
}

/// A row the importer had to leave out, and why.
struct ImportProblem: Identifiable {
    let line: Int
    let reason: String
    var id: Int { line }
}

/// Everything read from a file. `problems` are rows that couldn't be understood.
struct ParsedCSV {
    let rows: [ImportRow]
    let problems: [ImportProblem]
    /// Currency codes named in a Currency column, if the file has one.
    let currencies: Set<String>
}

/// What an import will do, shown before anything is saved.
struct ImportPreview {
    /// Rows that will be added.
    let rows: [ImportRow]
    /// Rows already in the app (same day, account, amount, category and note), so skipped.
    let duplicateCount: Int
    let problems: [ImportProblem]
    let newAccounts: [String]
    let newCategories: [String]
    /// Account each row without one will go to.
    let fallbackAccount: String
    let income: Double
    let expenses: Double
    let firstDate: Date?
    let lastDate: Date?
    let currencies: Set<String>
}

/// Thrown when a file can't be imported at all (as opposed to single bad rows).
enum ImportError: LocalizedError {
    case unreadable
    case empty
    case missingColumns

    var errorDescription: String? {
        switch self {
        case .unreadable:
            return "The file couldn't be opened. Pick a CSV file saved from a spreadsheet or bank."
        case .empty:
            return "This file has no rows to import."
        case .missingColumns:
            return "Couldn't find a Date and an Amount column. The first row of the file should name the columns, for example: Date, Type, Category, Account, Amount, Note."
        }
    }
}
