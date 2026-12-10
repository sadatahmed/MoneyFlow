//
//  GoalMoneyViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Form state for putting money into a goal or taking some out. The switch decides whether an
/// account is involved: on, the money leaves (or goes back to) the chosen account; off, only the
/// goal's total changes.
@MainActor
final class GoalMoneyViewModel: ObservableObject {
    @Published var amount = ""
    @Published var note = ""
    @Published var date = Date()
    @Published var usesAccount = true
    @Published var account: Account?
    @Published var alert: AlertContent?
    @Published private(set) var accounts: [Account] = []

    let goal: Goal
    /// `true` for "Take Out", `false` for "Add Money".
    let isTakingOut: Bool
    private let repository: GoalRepository
    private let accountsObserver: FetchedResultsObserver<Account>
    private var cancellables = Set<AnyCancellable>()

    init(goal: Goal, isTakingOut: Bool, repository: GoalRepository = GoalRepository(), accountRepository: AccountRepository = AccountRepository()) {
        self.goal = goal
        self.isTakingOut = isTakingOut
        self.repository = repository
        accountsObserver = accountRepository.observeAccounts()
        accountsObserver.$objects
            .sink { [weak self] list in
                guard let self else { return }
                self.accounts = list
                if list.isEmpty { self.usesAccount = false }
                let current = self.account
                if current == nil || !list.contains(where: { $0 == current }) {
                    self.account = list.first(where: \.isDefault) ?? list.first
                }
            }
            .store(in: &cancellables)
    }

    private var progress: GoalProgress { GoalProgress(goal: goal) }
    private var value: Double { AmountInput.parse(amount) ?? 0 }

    var title: String { isTakingOut ? "Take Out" : "Add Money" }
    var hasAccounts: Bool { !accounts.isEmpty }
    var headerText: String { "\(isTakingOut ? "From" : "To") \(goal.wrappedName)" }

    var switchTitle: String { isTakingOut ? "Put back into an account" : "Take from an account" }
    var switchFooter: String {
        if !hasAccounts { return "Add an account to move money between it and your goals." }
        if usesAccount && isTakingOut { return "The money goes back into the account you pick and shows in Transactions." }
        if usesAccount { return "The money leaves the account you pick and shows in Transactions." }
        return "No account changes: only the goal's total goes \(isTakingOut ? "down" : "up")."
    }

    /// "৳230,000.00 left after this" / "৳55,000.00 stays in the goal".
    var afterText: String {
        let goal = progress
        if value <= 0 {
            return isTakingOut ? "\(goal.saved.formattedCurrency) in this goal" : "\(goal.remaining.formattedCurrency) still to save"
        }
        if isTakingOut { return "\(max(0, goal.saved - value).formattedCurrency) stays in the goal" }
        let left = goal.target - goal.saved - value
        return left <= 0 ? "That reaches the goal" : "\(left.formattedCurrency) left after this"
    }

    /// Problems shown in red under the amount before the user taps the button.
    var validationHint: String? {
        guard value > 0 else { return nil }
        if isTakingOut && value > progress.saved + 0.005 { return "This goal only has \(progress.saved.formattedCurrency)." }
        if !isTakingOut, usesAccount, let account, !account.accountType.allowsNegativeBalance, value > account.balance {
            return "\(account.wrappedName) only has \(account.balance.formattedCurrency)."
        }
        return nil
    }

    var canSave: Bool { value > 0 && validationHint == nil && (!usesAccount || account != nil) }

    /// Returns `true` when saved and the sheet can close.
    func save() -> Bool {
        let chosen = usesAccount && hasAccounts ? account : nil
        do {
            if isTakingOut {
                try repository.takeOut(of: goal, amount: value, date: date, note: note, to: chosen)
            } else {
                try repository.addMoney(to: goal, amount: value, date: date, note: note, from: chosen)
            }
            return true
        } catch {
            alert = AlertContent(error: error, fallbackTitle: isTakingOut ? "Couldn't Take Out" : "Couldn't Add Money")
            return false
        }
    }
}
