//
//  CSVImporter.swift
//  MoneyFlow
//

import Foundation

/// Reads transactions from a CSV file: MoneyFlow's own export, or a sheet from a bank or
/// another app. Columns are found by their header names, so their order doesn't matter.
///
/// Understood columns (any case): Date, Type, Category, Account, Amount, Note (or Description /
/// Memo / Details / Payee), Currency, and separate Debit / Credit (Money out / Money in) columns.
/// Only Date and an amount are required. Without a Type, a negative amount is spending.
/// Works the same way as the Android app's importer.
enum CSVImporter {
    /// Reads a file the person picked in the Files app.
    static func read(url: URL) throws -> ParsedCSV {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { throw ImportError.unreadable }
        // Read as UTF-8 like the Android app; bytes that aren't UTF-8 become "�" rather than failing.
        return try parse(String(decoding: data, as: UTF8.self))
    }

    static func parse(_ text: String) throws -> ParsedCSV {
        let clean = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        let delimiter = detectDelimiter(clean)
        let records = tokenize(clean, delimiter: delimiter).filter { record in
            record.contains { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        guard records.count >= 2 else { throw ImportError.empty }

        let columns = Columns(header: records[0])
        guard let dateColumn = columns.date, columns.amount != nil || columns.debit != nil || columns.credit != nil else {
            throw ImportError.missingColumns
        }

        let body = records.dropFirst()
        let dayFirst = prefersDayFirst(body.compactMap { $0[safe: dateColumn] })
        var rows: [ImportRow] = []
        var problems: [ImportProblem] = []
        var currencies = Set<String>()

        for (index, record) in body.enumerated() {
            let line = index + 2
            func cell(_ column: Int?) -> String {
                guard let column, let value = record[safe: column] else { return "" }
                return value.trimmingCharacters(in: .whitespacesAndNewlines)
            }

            guard let date = parseDate(cell(dateColumn), dayFirst: dayFirst) else {
                problems.append(ImportProblem(line: line, reason: "Date \"\(cell(dateColumn))\" isn't a date"))
                continue
            }
            guard let signed = signedAmount(amount: cell(columns.amount), debit: cell(columns.debit), credit: cell(columns.credit)) else {
                problems.append(ImportProblem(line: line, reason: "No amount"))
                continue
            }
            guard signed != 0 else {
                problems.append(ImportProblem(line: line, reason: "Amount is zero"))
                continue
            }

            let type = typeFrom(cell(columns.type), category: cell(columns.category)) ?? (signed < 0 ? .expense : .income)
            let amount: Double
            switch type {
            case .income: amount = abs(signed)
            case .expense: amount = -abs(signed)
            case .transfer: amount = signed
            }
            let currency = cell(columns.currency).uppercased()
            if currency.count == 3 { currencies.insert(currency) }

            rows.append(ImportRow(
                line: line,
                date: date,
                type: type,
                signedAmount: amount,
                category: cell(columns.category),
                account: cell(columns.account),
                note: cell(columns.note)
            ))
        }
        return ParsedCSV(rows: rows, problems: problems, currencies: currencies)
    }

    // MARK: - Columns

    private struct Columns {
        let date, type, category, account, amount, debit, credit, note, currency: Int?

        init(header: [String]) {
            let names = header.map { $0.lowercased().filter(\.isLetter) }
            func find(_ options: String...) -> Int? {
                for option in options { if let index = names.firstIndex(of: option) { return index } }
                return nil
            }
            date = find("date", "transactiondate", "postingdate", "posteddate", "valuedate", "datetime", "time", "day")
            type = find("type", "transactiontype", "kind", "direction")
            category = find("category", "categoryname", "group")
            account = find("account", "accountname", "wallet", "source")
            amount = find("amount", "value", "sum", "total", "amt")
            debit = find("debit", "withdrawal", "withdrawals", "moneyout", "paidout", "out", "spent")
            credit = find("credit", "deposit", "deposits", "moneyin", "paidin", "in", "received")
            note = find("note", "notes", "description", "memo", "details", "payee", "title", "narration", "remarks", "particulars", "name")
            currency = find("currency", "ccy")
        }
    }

    // MARK: - Values

    private static func typeFrom(_ value: String, category: String) -> TransactionType? {
        let v = value.lowercased()
        if v.contains("transfer") { return .transfer }
        if v.contains("income") || v.contains("credit") || v.contains("deposit") || v == "in" { return .income }
        if v.contains("expense") || v.contains("debit") || v.contains("withdraw") || v.contains("payment") || v == "out" { return .expense }
        if v.isEmpty && category.caseInsensitiveCompare(TransactionType.transferCategory) == .orderedSame { return .transfer }
        return nil
    }

    /// Uses the Amount column, else Credit minus Debit. `nil` when no amount is given.
    private static func signedAmount(amount: String, debit: String, credit: String) -> Double? {
        if let value = parseNumber(amount) { return value }
        let out = parseNumber(debit)
        let inn = parseNumber(credit)
        if out == nil && inn == nil { return nil }
        return abs(inn ?? 0) - abs(out ?? 0)
    }

    /// Reads "1,234.50", "1.234,50", "(45.00)", "-৳ 300", "BDT 1,200" and similar.
    static func parseNumber(_ raw: String) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let negative = (trimmed.hasPrefix("(") && trimmed.hasSuffix(")")) || trimmed.contains("-") || trimmed.contains("−")
        var s = trimmed.filter { $0.isASCII && ($0.isNumber || $0 == "." || $0 == ",") }
        guard s.contains(where: \.isNumber) else { return nil }

        let lastDot = s.lastIndex(of: ".")
        let lastComma = s.lastIndex(of: ",")
        if let lastDot, let lastComma {
            s = lastComma > lastDot
                ? s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
                : s.replacingOccurrences(of: ",", with: "")
        } else if let lastComma, s.filter({ $0 == "," }).count == 1,
                  (1...2).contains(s.distance(from: lastComma, to: s.endIndex) - 1) {
            s = s.replacingOccurrences(of: ",", with: ".")
        } else {
            s = s.replacingOccurrences(of: ",", with: "")
        }
        guard let value = Double(s) else { return nil }
        return negative ? -value : value
    }

    // MARK: - Dates

    private static let dateTimeFormats = ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm"]
    private static let isoDates = ["yyyy-MM-dd", "yyyy/MM/dd", "yyyy.MM.dd"]
    private static let dayFirstDates = ["d/M/yyyy", "d-M-yyyy", "d.M.yyyy", "d/M/yy", "d-M-yy"]
    private static let monthFirstDates = ["M/d/yyyy", "M-d-yyyy", "M/d/yy"]
    private static let wordDates = ["d MMM yyyy", "d MMMM yyyy", "MMM d, yyyy", "MMMM d, yyyy", "d-MMM-yyyy", "d-MMM-yy", "EEE, d MMM yyyy", "EEE d MMM yyyy"]

    private static var formatters: [String: DateFormatter] = [:]

    private static func formatter(_ pattern: String) -> DateFormatter {
        if let cached = formatters[pattern] { return cached }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.isLenient = false
        formatter.dateFormat = pattern
        formatters[pattern] = formatter
        return formatter
    }

    /// Dates without a time are placed at midday, so they stay on the right day in every time zone.
    private static func parseDate(_ raw: String, dayFirst: Bool) -> Date? {
        guard !raw.isEmpty else { return nil }
        var value = raw.trimmingCharacters(in: .whitespaces)
        if value.hasSuffix("Z") { value.removeLast() }
        for pattern in dateTimeFormats where hasShape(of: pattern, value) {
            if let date = formatter(pattern).date(from: value) { return date }
        }

        // A date followed by a time we don't recognise: use the date part.
        let datePart = value.contains(":") ? String(value.split(separator: " ", omittingEmptySubsequences: false).first ?? "") : value
        let numeric = dayFirst ? dayFirstDates + monthFirstDates : monthFirstDates + dayFirstDates

        for pattern in isoDates + numeric + wordDates {
            for candidate in [datePart, value] where hasShape(of: pattern, candidate) {
                if let date = formatter(pattern).date(from: candidate) {
                    return Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: date)
                }
            }
        }
        return nil
    }

    /// Android's date parser is strict about widths: "yyyy" needs at least 4 digits, "yy", "MM",
    /// "dd", "HH", "mm" and "ss" exactly 2, "d" and "M" any number. `DateFormatter` is looser
    /// (it reads "26" as the year 26 with "yyyy"), so each candidate is checked against the
    /// pattern's shape first. That way both apps accept exactly the same dates.
    private static var shapes: [String: NSRegularExpression] = [:]

    private static func hasShape(of pattern: String, _ candidate: String) -> Bool {
        let regex: NSRegularExpression
        if let cached = shapes[pattern] {
            regex = cached
        } else {
            var source = "^"
            var chars = Array(pattern)[...]
            while let c = chars.first {
                if c == "'" {
                    chars = chars.dropFirst()
                    while let q = chars.first, q != "'" {
                        source += NSRegularExpression.escapedPattern(for: String(q))
                        chars = chars.dropFirst()
                    }
                    chars = chars.dropFirst()
                    continue
                }
                let run = chars.prefix { $0 == c }.count
                chars = chars.dropFirst(run)
                switch (c, run) {
                case ("y", 4...): source += "\\d{4,}"
                case ("y", _), ("H", _), ("m", _), ("s", _): source += "\\d{2}"
                case ("M", 3...), ("E", _): source += "[A-Za-z]+"
                case ("M", 2), ("d", 2): source += "\\d{2}"
                case ("M", _), ("d", _): source += "\\d+"
                default: source += NSRegularExpression.escapedPattern(for: String(repeating: c, count: run))
                }
            }
            source += "$"
            // The patterns are this file's own constants, so the expression always compiles.
            regex = try! NSRegularExpression(pattern: source, options: [.caseInsensitive])
            shapes[pattern] = regex
        }
        return regex.firstMatch(in: candidate, range: NSRange(candidate.startIndex..., in: candidate)) != nil
    }

    /// Decides whether "03/04/2026" means 3 April or March 4 by looking at the whole column:
    /// any first part over 12 means day-first; any second part over 12 means month-first.
    /// Day-first wins a tie, as in most of the world.
    private static func prefersDayFirst(_ values: [String]) -> Bool {
        for value in values {
            let parts = value.trimmingCharacters(in: .whitespaces).split(omittingEmptySubsequences: false, whereSeparator: { "/-.".contains($0) })
            guard parts.count >= 3, parts[0].count != 4, let first = Int(parts[0]), let second = Int(parts[1]) else { continue }
            if first > 12 { return true }
            if second > 12 { return false }
        }
        return true
    }

    // MARK: - CSV text

    /// Comma, semicolon or tab: whichever appears most in the header line.
    private static func detectDelimiter(_ text: String) -> Character {
        let header = text.split(whereSeparator: \.isNewline).first { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? ""
        return [",", ";", "\t"].max { a, b in header.filter { $0 == a }.count < header.filter { $0 == b }.count } ?? ","
    }

    /// Splits CSV text into records, honouring quoted fields that contain delimiters, quotes or line breaks.
    private static func tokenize(_ text: String, delimiter: Character) -> [[String]] {
        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var quoted = false
        let chars = Array(text.unicodeScalars.map(Character.init))
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if quoted && c == "\"" && i + 1 < chars.count && chars[i + 1] == "\"" {
                field.append("\"")
                i += 1
            } else if c == "\"" {
                quoted.toggle()
            } else if !quoted && c == delimiter {
                record.append(field)
                field = ""
            } else if !quoted && (c == "\n" || c == "\r") {
                if c == "\r" && i + 1 < chars.count && chars[i + 1] == "\n" { i += 1 }
                record.append(field)
                field = ""
                records.append(record)
                record = []
            } else {
                field.append(c)
            }
            i += 1
        }
        if !field.isEmpty || !record.isEmpty {
            record.append(field)
            records.append(record)
        }
        return records
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
