//
//  Double+Formatting.swift
//  MoneyFlow
//

import Foundation

/// The currency every amount is shown in: the one picked in Settings, else the device's.
enum CurrencySettings {
    static var code: String {
        let chosen = UserDefaults.standard.string(forKey: AppStorageKeys.currencyCode) ?? ""
        return chosen.isEmpty ? deviceCode : chosen
    }

    static var deviceCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    /// Formatters are expensive to create, so keep one per currency.
    private static var formatters: [String: NumberFormatter] = [:]

    static func formatter(for code: String = code) -> NumberFormatter {
        if let cached = formatters[code] { return cached }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.maximumFractionDigits = 2
        formatters[code] = formatter
        return formatter
    }
}

extension Double {
    /// The amount in the chosen currency, e.g. "৳19,100.00".
    var formattedCurrency: String {
        CurrencySettings.formatter().string(from: NSNumber(value: self)) ?? ""
    }

    /// Short axis label, e.g. 1.3K, 20K, 450.
    var compactAmount: String {
        if abs(self) < 1000 {
            return formatted(.number.precision(.fractionLength(0)))
        }
        return formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))
    }
}

/// Parsing and cleaning of typed amounts.
enum AmountInput {
    /// Reads "1,250.5" or "1250,5" style input. Returns `nil` for empty or invalid text.
    static func parse(_ text: String) -> Double? {
        let normalized = sanitized(text).replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty else { return nil }
        return Double(normalized)
    }

    /// Keeps digits and the first decimal separator, with at most two digits after it.
    static func sanitized(_ text: String) -> String {
        var result = ""
        var seenSeparator = false
        var decimals = 0
        for character in text {
            if character.isASCII, character.isNumber {
                if seenSeparator {
                    guard decimals < 2 else { continue }
                    decimals += 1
                }
                result.append(character)
            } else if (character == "." || character == ","), !seenSeparator {
                seenSeparator = true
                result.append(result.isEmpty ? "0." : ".")
            }
        }
        return result
    }

    /// Text for pre-filling an amount field, without trailing ".00".
    static func text(for value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.2f", value)
    }
}
