//
//  AddTransactionViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Form state for adding a new income/expense or editing an existing one.
@MainActor
final class AddTransactionViewModel: ObservableObject {
    // MARK: Form fields
    @Published var amount = ""
    @Published var category = ""
    @Published var note = ""
    @Published var type: TransactionType = .expense {
        didSet {
            if type != oldValue, !categoryOptions.contains(category) { category = "" }
        }
    }
    @Published var selectedAccount: Account?
    @Published var date = Date()

    // MARK: Repeat
    /// `nil` means the transaction does not repeat.
    @Published var repeatFrequency: RecurringFrequency?
    @Published var hasEndDate = false
    @Published var endDate = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()

    // MARK: Presentation
    @Published var showAddCategory = false
    @Published var alert: AlertContent?

    // MARK: Pickers
    @Published private(set) var accounts: [Account] = []
    @Published private(set) var storedCategories: [Category] = []

    /// Set when editing; `nil` when adding.
    let editingTransaction: Transaction?

    private let transactionRepository: TransactionRepository
    private let accountsObserver: FetchedResultsObserver<Account>
    private let categoriesObserver: FetchedResultsObserver<Category>
    private var cancellables = Set<AnyCancellable>()
    /// When editing: the amount and account as saved, so that amount counts as available again.
    private var originalAmount: Double = 0
    private var originalAccount: Account?
    /// Notes from recent income and spending, for the suggestion chips.
    private let suggester: NoteSuggester
    /// The usual-note chips stay hidden when editing a transaction that already has a note.
    private let showsUsualNotes: Bool

    /// - Parameters:
    ///   - transaction: pass to edit; `nil` to add.
    ///   - account: account to preselect when adding (e.g. from an account's screen).
    ///   - type: starting type when adding.
    init(
        transaction: Transaction? = nil,
        account: Account? = nil,
        type: TransactionType = .expense,
        transactionRepository: TransactionRepository = TransactionRepository(),
        accountRepository: AccountRepository = AccountRepository(),
        categoryRepository: CategoryRepository = CategoryRepository()
    ) {
        editingTransaction = transaction
        self.transactionRepository = transactionRepository
        suggester = NoteSuggester(transactions: (try? transactionRepository.allTransactions()) ?? [])
        showsUsualNotes = !(transaction?.wrappedNote.trimmingCharacters(in: .whitespaces).isEmpty == false)
        self.type = type
        selectedAccount = account
        accountsObserver = accountRepository.observeAccounts()
        categoriesObserver = categoryRepository.observeCategories()
        accountsObserver.$objects.assign(to: &$accounts)
        categoriesObserver.$objects.assign(to: &$storedCategories)

        if let transaction {
            prefill(from: transaction)
        }

        // Preselect the default account (or the only one) so most entries need no extra tap.
        $accounts
            .sink { [weak self] accounts in
                guard let self, self.selectedAccount == nil else { return }
                self.selectedAccount = accounts.first(where: \.isDefault) ?? (accounts.count == 1 ? accounts.first : nil)
            }
            .store(in: &cancellables)
    }

    var isEditing: Bool { editingTransaction != nil }
    var title: String { isEditing ? "Edit Transaction" : "New Transaction" }
    var saveButtonTitle: String { isEditing ? "Save Changes" : "Add \(type.title)" }
    var hasAccounts: Bool { !accounts.isEmpty }

    /// Categories for the chosen type: built-in ones first, then the user's own.
    var categoryOptions: [String] {
        let custom = storedCategories
            .compactMap(\.name)
            .filter { !CategoryRepository.isBuiltIn($0) }
        let builtIn = type == .income ? CategoryRepository.incomeCategories : CategoryRepository.defaultCategories
        var options = builtIn.filter { $0 != "Other" } + custom + ["Other"]
        // Keep an edited transaction's category even if it is no longer offered.
        if !category.isEmpty, !options.contains(category) { options.insert(category, at: 0) }
        return options
    }

    var isFormValid: Bool {
        (AmountInput.parse(amount) ?? 0) > 0 && selectedAccount != nil && !category.isEmpty
    }

    /// Whether `account` can't cover the expense being entered (credit accounts always can).
    /// Shown as a warning tag on the account option, before the user tries to save.
    func isShortOfFunds(_ account: Account) -> Bool {
        guard let value = AmountInput.parse(amount) else { return false }
        if type != .expense || account.accountType.allowsNegativeBalance { return false }
        let available = account.balance + (account == originalAccount ? originalAmount : 0)
        return available < value
    }

    // MARK: Note suggestions

    /// The chips as they were when Note got focus. While typing they stay put, so they never
    /// appear or vanish above the field and push it around.
    private var usualNotesAtFocus: [String]?

    /// Called when the Note field gains or loses focus.
    func noteFocusChanged(_ isFocused: Bool) {
        usualNotesAtFocus = isFocused ? liveUsualNotes : nil
    }

    /// The notes used most with the chosen category, shown as chips above Details.
    /// Hidden once the person types their own note, so the chips never fight their text.
    var usualNotes: [String] {
        usualNotesAtFocus ?? liveUsualNotes
    }

    private var liveUsualNotes: [String] {
        guard showsUsualNotes, !category.isEmpty else { return [] }
        let notes = suggester.usualNotes(for: category, type: type)
        let typed = note.trimmingCharacters(in: .whitespaces)
        guard typed.isEmpty || notes.contains(where: { NoteSuggester.same($0, typed) }) else { return [] }
        return notes
    }

    /// Whether `suggestion` is the note currently in the Note field.
    func isChosenNote(_ suggestion: String) -> Bool {
        NoteSuggester.same(suggestion, note.trimmingCharacters(in: .whitespaces))
    }

    /// Tapping a chip fills the note; tapping the chosen chip again clears it.
    func chooseUsualNote(_ suggestion: String) {
        note = isChosenNote(suggestion) ? "" : suggestion
    }

    /// Past notes matching what's typed in Note, for the bar above the keyboard.
    var typedNoteMatches: [String] {
        suggester.matches(for: note, category: category, type: type)
    }

    /// "BKASH balance ৳9,700.00" under the amount, so the user knows what's available.
    var balanceHint: String? {
        guard let account = selectedAccount else { return nil }
        return "\(account.wrappedName) balance \(account.balance.formattedCurrency)"
    }

    var repeatFooter: String? {
        guard let repeatFrequency,
              let next = repeatFrequency.occurrence(1, after: date) else { return nil }
        return "Next on \(next.appFormatted("d MMMM yyyy")). Future entries are added automatically."
    }

    /// Saves the form. Returns `true` when the sheet can close; on failure `alert` is set.
    func save() -> Bool {
        guard let value = AmountInput.parse(amount), value > 0 else {
            alert = AlertContent(error: TransactionError.invalidAmount)
            return false
        }
        guard let account = selectedAccount else { return false }

        let draft = TransactionDraft(
            amount: value,
            type: type,
            category: category,
            note: note,
            date: date,
            account: account,
            recurrence: repeatFrequency.map {
                Recurrence(frequency: $0, startDate: date, endDate: hasEndDate ? endOfDay(endDate) : nil)
            }
        )

        do {
            if let editingTransaction {
                try transactionRepository.update(editingTransaction, with: draft)
            } else {
                try transactionRepository.add(draft)
                if type == .expense {
                    BudgetAlertService.shared.expenseRecorded(amount: value, category: category)
                }
            }
            return true
        } catch {
            alert = AlertContent(error: error)
            return false
        }
    }

    /// The last moment of `day`, so a repeat that ends on a date still includes that whole day.
    private func endOfDay(_ day: Date) -> Date {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        return calendar.date(byAdding: DateComponents(day: 1, second: -1), to: start) ?? day
    }

    private func prefill(from transaction: Transaction) {
        amount = AmountInput.text(for: abs(transaction.amount))
        type = transaction.transactionType == .income ? .income : .expense
        category = transaction.category ?? ""
        note = transaction.note ?? ""
        selectedAccount = transaction.account
        originalAccount = transaction.account
        originalAmount = abs(transaction.amount)
        date = transaction.wrappedDate

        if let recurring = transaction.recurring {
            repeatFrequency = recurring.wrappedFrequency
            if let end = recurring.endDate {
                hasEndDate = true
                endDate = end
            }
        }
    }
}

/// Ranks notes from recent income and spending so the form can offer them again.
///
/// Notes count as the same when they differ only in capitals or surrounding spaces; the most
/// recent spelling is shown. Transfers and goal moves are left out, since their notes aren't habits.
struct NoteSuggester {
    private struct Entry {
        let text: String
        let key: String
        let category: String
        let type: TransactionType
        var count: Int
        var lastUsed: Date
    }

    /// One entry per note, category and type.
    private let entries: [Entry]

    init(transactions: [Transaction], now: Date = Date(), days: Int = 90) {
        let since = Calendar.current.date(byAdding: .day, value: -days, to: now) ?? now
        var byKey: [String: Entry] = [:]
        var order: [String] = []
        // Newest first, so the first spelling seen is the most recent one.
        for transaction in transactions.sorted(by: { $0.wrappedDate > $1.wrappedDate }) {
            guard transaction.wrappedDate >= since,
                  !transaction.isTransferEntry, !transaction.isGoalEntry else { continue }
            let type = transaction.transactionType
            guard type == .income || type == .expense else { continue }
            let text = transaction.wrappedNote.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            let key = text.lowercased()
            let category = transaction.wrappedCategory
            let id = "\(type.rawValue)|\(category.lowercased())|\(key)"
            if var entry = byKey[id] {
                entry.count += 1
                byKey[id] = entry
            } else {
                byKey[id] = Entry(text: text, key: key, category: category, type: type,
                                  count: 1, lastUsed: transaction.wrappedDate)
                order.append(id)
            }
        }
        entries = order.compactMap { byKey[$0] }
    }

    /// Whether two notes are the same apart from capitals.
    static func same(_ a: String, _ b: String) -> Bool {
        a.caseInsensitiveCompare(b) == .orderedSame
    }

    /// The notes used most with `category`, most-used first and then most recent.
    func usualNotes(for category: String, type: TransactionType, limit: Int = 5) -> [String] {
        entries
            .filter { $0.type == type && Self.same($0.category, category) }
            .sorted { ($0.count, $0.lastUsed) > ($1.count, $1.lastUsed) }
            .prefix(limit)
            .map(\.text)
    }

    /// Notes matching `query` once at least two letters are typed. Notes that start with it come
    /// first, then notes with a word starting with it; the chosen category's notes rank higher.
    func matches(for query: String, category: String, type: TransactionType, limit: Int = 3) -> [String] {
        let typed = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard typed.count >= 2 else { return [] }

        struct Candidate {
            var text: String
            var rank: Int
            var inCategory: Bool
            var count: Int
            var lastUsed: Date
        }
        var candidates: [String: Candidate] = [:]
        for entry in entries where entry.type == type && entry.key != typed {
            let rank: Int
            if entry.key.hasPrefix(typed) {
                rank = 0
            } else if entry.key.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains(where: { $0.hasPrefix(typed) }) {
                rank = 1
            } else {
                continue
            }
            let inCategory = Self.same(entry.category, category)
            if var candidate = candidates[entry.key] {
                candidate.count += entry.count
                candidate.inCategory = candidate.inCategory || inCategory
                if entry.lastUsed > candidate.lastUsed {
                    candidate.lastUsed = entry.lastUsed
                    candidate.text = entry.text
                }
                candidates[entry.key] = candidate
            } else {
                candidates[entry.key] = Candidate(text: entry.text, rank: rank, inCategory: inCategory,
                                                  count: entry.count, lastUsed: entry.lastUsed)
            }
        }
        return candidates.values
            .sorted {
                if $0.rank != $1.rank { return $0.rank < $1.rank }
                if $0.inCategory != $1.inCategory { return $0.inCategory }
                return ($0.count, $0.lastUsed) > ($1.count, $1.lastUsed)
            }
            .prefix(limit)
            .map(\.text)
    }
}
