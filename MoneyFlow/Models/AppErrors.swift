//
//  AppErrors.swift
//  MoneyFlow
//

import Foundation

/// Business-rule failures when recording money movements.
enum TransactionError: LocalizedError {
    case insufficientFunds(balance: Double, amount: Double)
    case invalidAmount
    case sameAccount

    var title: String {
        switch self {
        case .insufficientFunds: return "Insufficient Funds"
        case .invalidAmount: return "Invalid Amount"
        case .sameAccount: return "Same Account"
        }
    }

    var errorDescription: String? {
        switch self {
        case let .insufficientFunds(balance, amount):
            return "This account has \(balance.formattedCurrency), which is less than \(amount.formattedCurrency)."
        case .invalidAmount:
            return "Enter an amount greater than zero."
        case .sameAccount:
            return "Choose two different accounts."
        }
    }
}

/// Failures when creating or deleting a category.
enum CategoryError: LocalizedError {
    case duplicate
    case emptyName
    case builtIn

    var errorDescription: String? {
        switch self {
        case .duplicate: return "A category with this name already exists."
        case .emptyName: return "Enter a category name."
        case .builtIn: return "Built-in categories can't be deleted."
        }
    }
}

/// Failures when saving a budget or an account.
enum ValidationError: LocalizedError {
    case duplicateBudget(category: String)
    case invalidLimit
    case emptyAccountName

    var errorDescription: String? {
        switch self {
        case let .duplicateBudget(category): return "There is already a budget for \(category). Edit that one instead."
        case .invalidLimit: return "Enter a limit greater than zero."
        case .emptyAccountName: return "Enter a name for the account."
        }
    }
}

/// Failures when saving a goal or moving money in and out of one.
enum GoalError: LocalizedError {
    case emptyName
    case invalidTarget
    case notEnoughSaved(saved: Double)

    var errorDescription: String? {
        switch self {
        case .emptyName: return "Enter a name for the goal."
        case .invalidTarget: return "Enter a target amount greater than zero."
        case let .notEnoughSaved(saved): return "This goal only has \(saved.formattedCurrency) saved."
        }
    }
}

/// A title + message pair a view can show in an alert.
struct AlertContent: Identifiable {
    let id = UUID()
    let title: String
    let message: String

    init(title: String, message: String) {
        self.title = title
        self.message = message
    }

    /// Builds an alert from any error, using a domain title where one exists.
    init(error: Error, fallbackTitle: String = "Error") {
        if let transactionError = error as? TransactionError {
            title = transactionError.title
        } else {
            title = fallbackTitle
        }
        message = error.localizedDescription
    }
}
