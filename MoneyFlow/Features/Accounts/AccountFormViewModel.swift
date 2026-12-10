//
//  AccountFormViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Form state for creating an account or editing one (including correcting its balance).
@MainActor
final class AccountFormViewModel: ObservableObject {
    @Published var name = ""
    @Published var type: AccountType = .checking
    /// Always entered as a positive number. For credit accounts it is the amount owed.
    @Published var balance = ""
    @Published var isDefault = false
    @Published var showingDeleteConfirmation = false
    @Published var alert: AlertContent?

    /// Set when editing; `nil` when creating.
    let editingAccount: Account?
    private let repository: AccountRepository

    init(account: Account? = nil, repository: AccountRepository = AccountRepository()) {
        editingAccount = account
        self.repository = repository
        if let account {
            name = account.name ?? ""
            type = account.accountType
            balance = AmountInput.text(for: abs(account.balance))
            isDefault = account.isDefault
        }
    }

    var isEditing: Bool { editingAccount != nil }
    var title: String { isEditing ? "Edit Account" : "New Account" }
    var saveButtonTitle: String { isEditing ? "Save Changes" : "Add Account" }

    var balanceLabel: String {
        if type == .credit { return "Amount owed" }
        return isEditing ? "Current balance" : "Opening balance"
    }

    var balanceFooter: String? {
        if type == .credit { return "Spending on a credit account adds to what you owe. Transfer into it to record a payment." }
        if isEditing { return "Change this only to match your real balance. It isn't recorded as a transaction." }
        return nil
    }

    var namePlaceholder: String {
        switch type {
        case .checking: return "e.g. City Bank"
        case .savings: return "e.g. Emergency fund"
        case .credit: return "e.g. Visa card"
        case .cash: return "e.g. Wallet"
        case .investment: return "e.g. DPS"
        }
    }

    var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var deleteMessage: String {
        let count = editingAccount?.transactions?.count ?? 0
        return count == 0
            ? "This account will be removed."
            : "This account and its \(count) transaction\(count == 1 ? "" : "s") will be deleted. This can't be undone."
    }

    /// Returns `true` when saved and the sheet can close; on failure `alert` is set.
    func save() -> Bool {
        let amount = AmountInput.parse(balance) ?? 0
        let signed = type == .credit ? -amount : amount
        do {
            if let editingAccount {
                try repository.update(editingAccount, name: name, type: type, balance: signed, isDefault: isDefault)
            } else {
                try repository.createAccount(name: name, type: type, balance: signed, isDefault: isDefault)
            }
            return true
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Save Account")
            return false
        }
    }

    /// Returns `true` when deleted and the sheet can close.
    func delete() -> Bool {
        guard let editingAccount else { return false }
        do {
            try repository.delete(editingAccount)
            return true
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Delete Account")
            return false
        }
    }
}
