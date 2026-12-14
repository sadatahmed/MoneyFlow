//
//  AppSettings.swift
//  MoneyFlow
//

import Foundation

/// Light / dark mode choice. Stored under `AppStorageKeys.appearance`.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// Currencies offered in Settings. The device currency is always offered too.
enum CurrencyOption {
    static let common = ["BDT", "USD", "EUR", "GBP", "INR", "PKR", "JPY", "CNY", "CAD", "AUD", "SGD", "MYR", "AED", "SAR"]

    /// The device currency first, then the common list without duplicates.
    static var all: [String] {
        let device = CurrencySettings.deviceCode
        return [device] + common.filter { $0 != device }
    }

    /// "BDT – Bangladeshi Taka".
    static func title(for code: String) -> String {
        let name = Locale.current.localizedString(forCurrencyCode: code) ?? code
        return "\(code) – \(name)"
    }
}
