//
//  AppStorageKeys.swift
//  MoneyFlow
//

import Foundation

/// UserDefaults keys shared between views and view models.
enum AppStorageKeys {
    /// `true` until the user finishes onboarding (or resets the app).
    static let isFirstLaunch = "isFirstLaunch"
    /// The name used in the Dashboard greeting. Empty means "no name".
    static let userName = "userName"
    /// ISO currency code chosen in Settings. Empty means "use the device's currency".
    static let currencyCode = "currencyCode"
    /// `AppearanceMode` raw value.
    static let appearance = "appearance"
    /// Whether to notify when spending nears or passes a budget.
    static let budgetAlertsEnabled = "budgetAlertsEnabled"
}
