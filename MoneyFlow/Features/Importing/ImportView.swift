//
//  ImportView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet shown after picking a CSV file: a preview of what will be added, then the import.
struct ImportView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: ImportViewModel

    /// How many of the newest rows the preview shows, and how many unreadable rows it lists.
    private static let sampleRows = 5
    private static let shownProblems = 5

    init(url: URL) {
        _viewModel = StateObject(wrappedValue: ImportViewModel(url: url))
    }

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.phase {
                case .reading:
                    page {
                        VStack(spacing: 14) {
                            ProgressView()
                                .controlSize(.large)
                                .tint(AppPalette.ink)
                            Text("Reading \(viewModel.fileName)…")
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                    }
                case let .failed(reason):
                    page {
                        message(
                            icon: "exclamationmark.circle.fill",
                            title: "Can't import this file",
                            body: reason,
                            action: "Choose Another File"
                        )
                    }
                case let .imported(count, newAccounts):
                    page {
                        message(
                            icon: "checkmark.circle.fill",
                            title: "Imported \(count) \(count == 1 ? "transaction" : "transactions")",
                            body: "They now show in Transactions, Budgets and the Dashboard."
                                + (newAccounts > 0 ? " New accounts are in the Accounts tab." : ""),
                            action: "Done"
                        )
                    }
                case let .ready(preview):
                    readyContent(preview)
                }
            }
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle("Import CSV")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if case .imported = viewModel.phase {
                        Button("Done") { dismiss() }
                    } else {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
            .alert($viewModel.alert)
            .task { viewModel.load() }
        }
    }

    private func page<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                content()
            }
            .padding(20)
        }
    }

    /// Full-page result: a large badge, a title, an explanation and one button.
    private func message(icon: String, title: String, body: String, action: String) -> some View {
        VStack(spacing: 14) {
            IconBadge(systemName: icon, size: 72, filled: true, largeGlyph: true)
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(AppPalette.ink)
                .multilineTextAlignment(.center)
            Text(body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Color.clear.frame(height: 0)
            Button(action) { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    // MARK: - Preview

    @ViewBuilder
    private func readyContent(_ preview: ImportPreview) -> some View {
        let count = preview.rows.count
        if count > 0 {
            page { previewContent(preview) }
                .primaryAction("Import \(count) \(count == 1 ? "transaction" : "transactions")", isEnabled: true) {
                    viewModel.importRows()
                }
        } else {
            page { previewContent(preview) }
        }
    }

    @ViewBuilder
    private func previewContent(_ preview: ImportPreview) -> some View {
        fileSummary(preview)

        if preview.rows.isEmpty {
            Text(preview.duplicateCount > 0
                 ? "Everything in this file is already in MoneyFlow, so there's nothing new to add."
                 : "None of the rows in this file could be read.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            if let notice = currencyNotice(preview) {
                AppCard(padding: 14) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 17))
                            .foregroundStyle(AppPalette.ink)
                        Text(notice)
                            .font(.footnote)
                            .foregroundStyle(AppPalette.ink)
                    }
                }
            }

            let missingAccount = preview.rows.contains { $0.account.isEmpty }
            FormCard("First rows", footer: missingAccount ? "Rows without an account go to \(preview.fallbackAccount)." : nil) {
                let newest = preview.rows.sorted { $0.date > $1.date }.prefix(Self.sampleRows)
                ForEach(Array(newest.enumerated()), id: \.offset) { index, row in
                    if index > 0 { Divider().padding(.leading, 70) }
                    sampleRow(row, fallbackAccount: preview.fallbackAccount)
                }
                if preview.rows.count > Self.sampleRows {
                    FormDivider()
                    Text("and \(preview.rows.count - Self.sampleRows) more")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                }
            }

            if !preview.newAccounts.isEmpty || !preview.newCategories.isEmpty {
                let items = preview.newAccounts.map { (icon: "building.columns.fill", title: "\($0) · account") }
                    + preview.newCategories.map { (icon: CategoryStyle.icon(for: $0), title: "\($0) · category") }
                FormCard("Will be created", footer: preview.newAccounts.isEmpty ? nil : "New accounts start at zero.") {
                    ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                        if index > 0 { Divider().padding(.leading, 62) }
                        HStack(spacing: 12) {
                            IconBadge(systemName: item.icon, size: 36)
                            Text(item.title)
                                .foregroundStyle(AppPalette.ink)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }
                }
            }

            FormCard(footer: viewModel.adjustBalances
                ? "Each transaction changes its account's balance, as if you'd added it by hand."
                : "Balances stay as they are. Use this when your balances already include these transactions.") {
                HStack {
                    Text("Update account balances")
                        .foregroundStyle(AppPalette.ink)
                    Spacer(minLength: 8)
                    Toggle("Update account balances", isOn: $viewModel.adjustBalances)
                        .labelsHidden()
                        .tint(AppPalette.ink)
                }
                .padding(.leading, 16)
                .padding(.trailing, 12)
                .padding(.vertical, 6)
            }
        }

        if preview.duplicateCount > 0 || !preview.problems.isEmpty {
            FormCard("Skipped") {
                if preview.duplicateCount > 0 {
                    skippedLine(
                        title: "\(preview.duplicateCount) already in MoneyFlow",
                        detail: "Same day, account, amount, category and note."
                    )
                }
                if !preview.problems.isEmpty {
                    if preview.duplicateCount > 0 { FormDivider() }
                    skippedLine(title: "\(preview.problems.count) couldn't be read", detail: problemList(preview.problems))
                }
            }
        }
    }

    private func fileSummary(_ preview: ImportPreview) -> some View {
        AppCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    IconBadge(systemName: "doc.text.fill", size: 52, filled: true, largeGlyph: true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(viewModel.fileName)
                            .font(.headline)
                            .foregroundStyle(AppPalette.ink)
                            .lineLimit(1)
                        Text((["\(preview.rows.count) new"] + [dateRange(preview)].compactMap { $0 }).joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if !preview.rows.isEmpty {
                    HStack(alignment: .top) {
                        figure("Money in", value: "+" + preview.income.formattedCurrency, alignment: .leading)
                        figure("Money out", value: "−" + preview.expenses.formattedCurrency, alignment: .trailing)
                    }
                }
            }
        }
    }

    private func figure(_ title: String, value: String, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(AppPalette.ink)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }

    /// "3 Mar 2026", "3 Mar – 9 Apr 2026" or "3 Dec 2025 – 9 Jan 2026"; nil when nothing is new.
    private func dateRange(_ preview: ImportPreview) -> String? {
        guard let first = preview.firstDate, let last = preview.lastDate else { return nil }
        let calendar = Calendar.current
        if calendar.isDate(first, inSameDayAs: last) { return first.appFormatted("d MMM yyyy") }
        if calendar.component(.year, from: first) == calendar.component(.year, from: last) {
            return "\(first.appFormatted("d MMM")) – \(last.appFormatted("d MMM yyyy"))"
        }
        return "\(first.appFormatted("d MMM yyyy")) – \(last.appFormatted("d MMM yyyy"))"
    }

    private func currencyNotice(_ preview: ImportPreview) -> String? {
        let others = preview.currencies.subtracting([viewModel.appCurrency])
        guard !others.isEmpty else { return nil }
        return "This file is in \(others.sorted().joined(separator: ", ")), and MoneyFlow shows \(viewModel.appCurrency). Amounts are imported as they are, without converting."
    }

    private func problemList(_ problems: [ImportProblem]) -> String {
        let shown = problems.prefix(Self.shownProblems).map { "Row \($0.line): \($0.reason)" }.joined(separator: "\n")
        let more = problems.count > Self.shownProblems ? "\nand \(problems.count - Self.shownProblems) more" : ""
        return shown + more
    }

    private func sampleRow(_ row: ImportRow, fallbackAccount: String) -> some View {
        let category = row.type == .transfer
            ? TransactionType.transferCategory
            : (row.category.isEmpty ? "Other" : row.category)
        let sign = row.signedAmount > 0 && row.type != .transfer ? "+" : ""
        return HStack(spacing: 12) {
            IconBadge(systemName: CategoryStyle.icon(for: category), size: 44, largeGlyph: true)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.note.isEmpty ? category : row.note)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(AppPalette.ink)
                    .lineLimit(1)
                Text("\(category) · \(row.account.isEmpty ? fallbackAccount : row.account) · \(row.date.appFormatted("d MMM yyyy"))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(sign + row.signedAmount.formattedCurrency)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(row.signedAmount > 0 && row.type == .income ? AnyShapeStyle(AppPalette.ink) : AnyShapeStyle(.secondary))
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func skippedLine(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .fontWeight(.semibold)
                .foregroundStyle(AppPalette.ink)
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
    }
}
