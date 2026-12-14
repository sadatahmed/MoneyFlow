//
//  CSVExporter.swift
//  MoneyFlow
//

import Foundation

/// Writes transactions to a CSV file that opens in Numbers, Excel or Google Sheets.
enum CSVExporter {
    static func makeFile(from transactions: [Transaction]) throws -> URL {
        // The calendar day on this phone, like the Android app. (ISO8601DateFormatter uses UTC,
        // which moves late-night transactions to the wrong day east of Greenwich.)
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.timeZone = .current
        dateFormatter.dateFormat = "yyyy-MM-dd"

        var lines = ["Date,Type,Category,Account,Amount,Currency,Note"]
        for transaction in transactions {
            let fields = [
                dateFormatter.string(from: transaction.wrappedDate),
                transaction.transactionType.title,
                transaction.wrappedCategory,
                transaction.account?.wrappedName ?? "",
                String(format: "%.2f", transaction.amount),
                CurrencySettings.code,
                transaction.wrappedNote
            ]
            lines.append(fields.map(escape).joined(separator: ","))
        }

        let stamp = dateFormatter.string(from: Date())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("MoneyFlow-Transactions-\(stamp).csv")
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// Quotes a field when it contains a comma, quote or line break.
    private static func escape(_ field: String) -> String {
        guard field.contains(where: { [",", "\"", "\n", "\r"].contains($0) }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
