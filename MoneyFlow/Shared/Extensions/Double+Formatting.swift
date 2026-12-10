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
        formatter.currencySymbol = symbol(for: code, default: formatter.currencySymbol)
        formatter.maximumFractionDigits = 2
        formatters[code] = formatter
        return formatter
    }

    /// The currency's short sign, e.g. "৳" for BDT and "$" for USD, so amounts never show a
    /// code like "BDT 19,100.00" or "US$". Currencies without a sign (AED, SAR) keep their code.
    private static func symbol(for code: String, default fallback: String?) -> String {
        let sample = Decimal(0).formatted(.currency(code: code).presentation(.narrow).locale(Locale(identifier: "en_US")))
        let sign = sample.unicodeScalars
            .filter { !CharacterSet.decimalDigits.union(.whitespaces).union(CharacterSet(charactersIn: ".,-")).contains($0) }
        let result = String(String.UnicodeScalarView(sign))
        return result.isEmpty ? (fallback ?? code) : result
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

extension Date {
    /// Formatters are expensive to create, so keep one per pattern.
    private static var patternFormatters: [String: DateFormatter] = [:]

    /// The date in a fixed pattern, e.g. "d MMM, yyyy" → "10 Dec, 2026", matching the Android app
    /// instead of the region's own order.
    func appFormatted(_ pattern: String) -> String {
        if let formatter = Self.patternFormatters[pattern] { return formatter.string(from: self) }
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = pattern
        Self.patternFormatters[pattern] = formatter
        return formatter.string(from: self)
    }
}
