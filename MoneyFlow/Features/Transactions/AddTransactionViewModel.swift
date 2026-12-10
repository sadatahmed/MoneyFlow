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
