//
//  ImportViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Reads a picked CSV file, shows what importing it would do, then imports it on request.
@MainActor
final class ImportViewModel: ObservableObject {
    enum Phase {
        case reading
        case ready(ImportPreview)
        case failed(String)
        case imported(count: Int, newAccounts: Int)
    }

    @Published private(set) var phase: Phase = .reading
    /// On: each row moves its account balance, like adding it by hand.
    @Published var adjustBalances = true
    @Published var alert: AlertContent?

    let fileName: String
    private let url: URL
    private let repository: ImportRepository

    init(url: URL, repository: ImportRepository = ImportRepository()) {
        self.url = url
        self.repository = repository
        fileName = url.lastPathComponent
    }

    /// The app's currency, for warning when the file names a different one.
    var appCurrency: String { CurrencySettings.code }

    func load() {
        do {
            let parsed = try CSVImporter.read(url: url)
            phase = .ready(try repository.preview(parsed))
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    var preview: ImportPreview? {
        if case let .ready(preview) = phase { return preview }
        return nil
    }

    func importRows() {
        guard let preview, !preview.rows.isEmpty else { return }
        do {
            let count = try repository.importRows(of: preview, adjustBalances: adjustBalances)
            phase = .imported(count: count, newAccounts: preview.newAccounts.count)
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Import")
        }
    }
}
