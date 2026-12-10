//
//  AddTransferViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Form state for moving money between two accounts.
@MainActor
final class AddTransferViewModel: ObservableObject {
    @Published var amount = ""
    @Published var note = ""
    @Published var fromAccount: Account?
    @Published var toAccount: Account?
    @Published var date = Date()
    @Published var alert: AlertContent?
    @Published private(set) var accounts: [Account] = []

    private let transactionRepository: TransactionRepository
    private let accountsObserver: FetchedResultsObserver<Account>
    private var cancellables = Set<AnyCancellable>()

    init(
        from source: Account? = nil,
        transactionRepository: TransactionRepository = TransactionRepository(),
        accountRepository: AccountRepository = AccountRepository()
    ) {
        self.transactionRepository = transactionRepository
        fromAccount = source
        accountsObserver = accountRepository.observeAccounts()
        accountsObserver.$objects.assign(to: &$accounts)

        // Suggest sensible accounts: the default as source, the first other one as destination.
        $accounts
            .sink { [weak self] accounts in
                guard let self else { return }
                if self.fromAccount == nil {
                    self.fromAccount = accounts.first(where: \.isDefault) ?? accounts.first
                }
                if self.toAccount == nil {
                    self.toAccount = accounts.first { $0 != self.fromAccount }
                }
            }
            .store(in: &cancellables)
    }

    var canTransfer: Bool {
        (AmountInput.parse(amount) ?? 0) > 0 && fromAccount != nil && toAccount != nil && fromAccount != toAccount
    }

    var validationHint: String? {
        if let fromAccount, fromAccount == toAccount { return "Choose two different accounts." }
        if let fromAccount, let value = AmountInput.parse(amount),
           !fromAccount.accountType.allowsNegativeBalance, value > fromAccount.balance {
            return "\(fromAccount.wrappedName) only has \(fromAccount.balance.formattedCurrency)."
        }
        return nil
    }

    func swapAccounts() {
        (fromAccount, toAccount) = (toAccount, fromAccount)
    }

    /// Returns `true` when the transfer is recorded and the sheet can close; on failure `alert` is set.
    func transfer() -> Bool {
        guard let value = AmountInput.parse(amount), let fromAccount, let toAccount else { return false }
        do {
            try transactionRepository.transfer(amount: value, from: fromAccount, to: toAccount, date: date, note: note)
            return true
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Transfer Failed")
            return false
        }
    }
}
