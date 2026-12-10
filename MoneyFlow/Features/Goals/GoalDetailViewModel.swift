//
//  GoalDetailViewModel.swift
//  MoneyFlow
//

import Combine
import CoreData
import Foundation

/// One line of a goal's history, ready to show.
struct GoalHistoryLine: Identifiable {
    let entry: GoalEntry
    let title: String
    let subtitle: String
    let amountText: String
    var id: ObjectIdentifier { ObjectIdentifier(entry) }
    var isDeposit: Bool { entry.amount >= 0 }
}

/// State and actions for one goal's page.
@MainActor
final class GoalDetailViewModel: ObservableObject {
    let goal: Goal

    @Published var showingEdit = false
    @Published var moneySheet: MoneySheet?
    @Published var deletePreview: GoalDeletePreview?
    @Published var entryToDelete: GoalEntry?
    @Published var alert: AlertContent?
    /// Becomes `true` once the goal is deleted, so the page can close.
    @Published private(set) var isDeleted = false
    /// Becomes `true` when the goal disappears some other way (deleted on another phone and
    /// synced here), so the page can close instead of going blank.
    @Published private(set) var isGone = false
    @Published private(set) var entries: [GoalEntry] = []
    @Published private(set) var accounts: [Account] = []

    enum MoneySheet: String, Identifiable {
        case add, takeOut
        var id: String { rawValue }
    }

    private let repository: GoalRepository
    private let entriesObserver: FetchedResultsObserver<GoalEntry>
    private let accountsObserver: FetchedResultsObserver<Account>
    private var goalChanges: AnyCancellable?
    private var contextChanges: AnyCancellable?

    init(goal: Goal, repository: GoalRepository = GoalRepository(), accountRepository: AccountRepository = AccountRepository()) {
        self.goal = goal
        self.repository = repository
        entriesObserver = repository.observeEntries()
        accountsObserver = accountRepository.observeAccounts()
        entriesObserver.$objects.assign(to: &$entries)
        accountsObserver.$objects.assign(to: &$accounts)
        goalChanges = goal.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        if let context = goal.managedObjectContext {
            contextChanges = NotificationCenter.default
                .publisher(for: .NSManagedObjectContextObjectsDidChange, object: context)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] note in self?.checkGoalStillExists(note) }
        }
    }

    private func checkGoalStillExists(_ note: Notification) {
        guard !isGone else { return }
        let removedKeys = [NSDeletedObjectsKey, NSInvalidatedObjectsKey]
        let removed = removedKeys.contains { key in
            (note.userInfo?[key] as? Set<NSManagedObject>)?.contains(goal) == true
        }
        let invalidatedAll = note.userInfo?[NSInvalidatedAllObjectsKey] != nil
        if removed || invalidatedAll || goal.isDeleted || goal.managedObjectContext == nil {
            isGone = true
        }
    }

    /// `nil` once the goal is gone (deleted here or on another phone).
    var progress: GoalProgress? {
        guard !goal.isDeleted, goal.managedObjectContext != nil else { return nil }
        _ = entries.count
        return GoalProgress(goal: goal)
    }

    var history: [GoalHistoryLine] {
        guard let progress else { return [] }
        let names = Dictionary(accounts.compactMap { account in account.id.map { ($0, account.wrappedName) } }, uniquingKeysWith: { first, _ in first })
        return progress.entries.map { entry in
            let isDeposit = entry.amount >= 0
            let account = entry.accountID.map { names[$0] ?? "a deleted account" }
            let place: String
            switch (account, isDeposit) {
            case let (name?, true): place = "from \(name)"
            case let (name?, false): place = "to \(name)"
            case (nil, true): place = "not from an account"
            case (nil, false): place = "not to an account"
            }
            let note = entry.wrappedNote
            let ownNote = note.isEmpty || note == GoalRepository.alreadySavedNote ? nil : note
            let title: String
            if note == GoalRepository.alreadySavedNote && entry.accountID == nil {
                title = "Already saved"
            } else {
                title = isDeposit ? "Added" : "Taken out"
            }
            let subtitle = [entry.wrappedDate.appFormatted("d MMM yyyy"), place, ownNote]
                .compactMap { $0 }
                .joined(separator: " · ")
            return GoalHistoryLine(
                entry: entry,
                title: title,
                subtitle: subtitle,
                amountText: (isDeposit ? "+" : "-") + abs(entry.amount).formattedCurrency
            )
        }
    }

    /// Works out where the money goes, then asks for confirmation.
    func requestDelete() {
        deletePreview = repository.deletePreview(for: goal)
    }

    var deleteMessage: String {
        guard let preview = deletePreview else { return "" }
        var lines: [String] = []
        if !preview.refunds.isEmpty {
            lines.append("Money taken from accounts goes back:")
            for refund in preview.refunds {
                let amount = refund.amount >= 0 ? "+\(refund.amount.formattedCurrency)" : "-\((-refund.amount).formattedCurrency)"
                lines.append("•  \(refund.name): \(amount)")
            }
        }
        if preview.removed > 0 {
            if !lines.isEmpty { lines.append("") }
            lines.append("\(preview.removed.formattedCurrency) that wasn't taken from an account is removed with the goal.")
        }
        if lines.isEmpty { lines.append("Nothing has been saved yet, so no account changes.") }
        return lines.joined(separator: "\n")
    }

    func delete() {
        deletePreview = nil
        do {
            try repository.delete(goal)
            isDeleted = true
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Delete Goal")
        }
    }

    var entryDeleteMessage: String {
        guard let entry = entryToDelete else { return "" }
        let amount = abs(entry.amount).formattedCurrency
        let account = entry.transactionID != nil ? repository.account(withID: entry.accountID)?.wrappedName : nil
        switch (account, entry.amount >= 0) {
        case let (name?, true): return "\(amount) goes back to \(name) and comes off the goal."
        case let (name?, false): return "\(amount) comes off \(name) and goes back into the goal."
        case (nil, true): return "The goal's total goes down by \(amount). No account changes."
        case (nil, false): return "The goal's total goes up by \(amount). No account changes."
        }
    }

    func deleteEntry() {
        guard let entry = entryToDelete else { return }
        entryToDelete = nil
        do {
            try repository.deleteEntry(entry)
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Remove Entry")
        }
    }
}
