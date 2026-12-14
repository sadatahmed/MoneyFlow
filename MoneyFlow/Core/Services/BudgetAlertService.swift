//
//  BudgetAlertService.swift
//  MoneyFlow
//

import Foundation
import UserNotifications

/// Sends a local notification when new spending takes a budget past 80% or past its limit.
/// Only active when the user turns on "Budget alerts" in Settings.
final class BudgetAlertService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = BudgetAlertService()

    private let center = UNUserNotificationCenter.current()
    private let defaults = UserDefaults.standard

    /// Call once at launch so alerts also show while the app is open.
    func configure() {
        center.delegate = self
    }

    var isEnabled: Bool { defaults.bool(forKey: AppStorageKeys.budgetAlertsEnabled) }

    /// Asks for permission. Returns whether alerts can be shown.
    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Checks the budget for `category` after an expense of `amount` was recorded.
    func expenseRecorded(amount: Double, category: String,
                         budgetRepository: BudgetRepository = BudgetRepository(),
                         transactionRepository: TransactionRepository = TransactionRepository()) {
        guard isEnabled,
              let budget = try? budgetRepository.budgets(forCategory: category).first,
              let transactions = try? transactionRepository.allTransactions() else { return }

        let progress = BudgetProgress(budget: budget, transactions: transactions)
        guard progress.limit > 0 else { return }
        let before = (progress.spent - amount) / progress.limit
        let after = progress.fraction

        if before <= 1, after > 1 {
            notify(title: "\(progress.category) budget exceeded",
                   body: "You've spent \(progress.spent.formattedCurrency) of your \(progress.limit.formattedCurrency) \(progress.period.title.lowercased()) budget.")
        } else if before < 0.8, after >= 0.8 {
            notify(title: "\(progress.category) budget at \(Int(after * 100))%",
                   body: "\(progress.remaining.formattedCurrency) left for the next \(progress.daysLeft) days.")
        }
    }

    func removeAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    private func notify(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    // Show the banner even when MoneyFlow is in the foreground.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
