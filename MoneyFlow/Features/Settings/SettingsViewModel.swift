//
//  SettingsViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Actions for the Settings tab. Simple preferences are bound with `@AppStorage` in the view;
/// anything that touches data, files or permissions goes through here.
@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var showingResetConfirmation = false
    @Published var exportFile: ShareableFile?
    @Published var alert: AlertContent?
    @Published private(set) var transactionCount = 0
    @Published private(set) var repeatingCount = 0

    private let defaults: UserDefaults
    private let persistence: PersistenceController
    private let transactionsObserver: FetchedResultsObserver<Transaction>
    private let schedulesObserver: FetchedResultsObserver<RecurringTransaction>
    private let transactionRepository: TransactionRepository

    init(
        defaults: UserDefaults = .standard,
        persistence: PersistenceController = .shared,
        transactionRepository: TransactionRepository = TransactionRepository()
    ) {
        self.defaults = defaults
        self.persistence = persistence
        self.transactionRepository = transactionRepository
        transactionsObserver = transactionRepository.observeTransactions()
        schedulesObserver = transactionRepository.observeRecurringSchedules()
        transactionsObserver.$objects.map(\.count).assign(to: &$transactionCount)
        schedulesObserver.$objects.map(\.count).assign(to: &$repeatingCount)
    }

    var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    /// Turning alerts on asks for notification permission. Returns the value to keep.
    func budgetAlertsChanged(to enabled: Bool) async -> Bool {
        guard enabled else { return false }
        let granted = await BudgetAlertService.shared.requestAuthorization()
        if !granted {
            alert = AlertContent(
                title: "Notifications Are Off",
                message: "Allow notifications for MoneyFlow in the Settings app to get budget alerts."
            )
        }
        return granted
    }

    func exportTransactions() {
        do {
            let url = try CSVExporter.makeFile(from: transactionRepository.allTransactions())
            exportFile = ShareableFile(url: url)
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Export Failed")
        }
    }

    /// Deletes every account, transaction and budget, clears preferences and shows onboarding.
    func resetApp() {
        do {
            try persistence.deleteAllData()
            CategoryRepository(context: persistence.viewContext).seedDefaultCategories()
            BudgetAlertService.shared.removeAll()
            for key in [AppStorageKeys.userName, AppStorageKeys.currencyCode,
                        AppStorageKeys.appearance, AppStorageKeys.budgetAlertsEnabled] {
                defaults.removeObject(forKey: key)
            }
            defaults.set(true, forKey: AppStorageKeys.isFirstLaunch)
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Reset Failed")
        }
    }
}
