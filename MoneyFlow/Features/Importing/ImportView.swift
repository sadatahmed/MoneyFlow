//
//  ImportView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet shown after picking a CSV file: a preview of what will be added, then the import.
struct ImportView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: ImportViewModel

    init(url: URL) {
        _viewModel = StateObject(wrappedValue: ImportViewModel(url: url))
    }

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.phase {
                case .reading:
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Reading \(viewModel.fileName)…")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                case let .failed(reason):
                    message(title: "Can't import this file", body: reason, icon: "exclamationmark.triangle")
                case let .imported(count, newAccounts):
                    message(
                        title: "Imported \(count) \(count == 1 ? "transaction" : "transactions")",
                        body: newAccounts > 0
                            ? "\(newAccounts) new \(newAccounts == 1 ? "account was" : "accounts were") added. You'll find everything in Transactions."
                            : "You'll find everything in Transactions.",
                        icon: "checkmark.circle"
                    )
                case let .ready(preview):
                    content(preview)
                }
            }
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle("Import CSV")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if case .imported = viewModel.phase {
                        Button("Done") { dismiss() }.fontWeight(.semibold)
                    } else {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
            .alert($viewModel.alert)
            .task { viewModel.load() }
        }
    }

    private func message(title: String, body: String, icon: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .semibold))
                .frame(width: 88, height: 88)
                .background(Circle().fill(AppPalette.muted))
            Text(title)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)
            Text(body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func content(_ preview: ImportPreview) -> some View {
        let count = preview.rows.count
        ScrollView {
            VStack(spacing: 24) {
                summaryCard(preview)

                if let notice = currencyNotice(preview) {
                    Label(notice, systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(AppPalette.muted, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                if count > 0 {
                    FormCard("First rows", footer: count > 5 ? "And \(count - 5) more." : nil) {
                        ForEach(Array(preview.rows.prefix(5).enumerated()), id: \.offset) { index, row in
                            if index > 0 { FormDivider() }
                            sampleRow(row, fallbackAccount: preview.fallbackAccount)
                        }
                    }
                }

                if !preview.newAccounts.isEmpty || !preview.newCategories.isEmpty {
                    FormCard("Will be created", footer: preview.newAccounts.isEmpty ? nil : "New accounts start at zero.") {
                        ForEach(Array(preview.newAccounts.enumerated()), id: \.offset) { index, name in
                            if index > 0 { FormDivider() }
                            FormRow(icon: "building.columns", title: name) { Text("Account").foregroundStyle(.secondary) }
                        }
                        ForEach(Array(preview.newCategories.enumerated()), id: \.offset) { index, name in
                            if index > 0 || !preview.newAccounts.isEmpty { FormDivider() }
                            FormRow(icon: CategoryStyle.icon(for: name), title: name) { Text("Category").foregroundStyle(.secondary) }
                        }
                    }
                }

                if count > 0 {
                    FormCard(footer: viewModel.adjustBalances
                        ? "Each transaction changes its account's balance, as if you'd added it by hand."
                        : "Balances stay as they are. Use this when your balances already include these transactions.") {
                        FormRow(icon: "plusminus", title: "Update account balances") {
                            Toggle("Update account balances", isOn: $viewModel.adjustBalances)
                                .labelsHidden()
                                .tint(AppPalette.ink)
                        }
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
                        ForEach(Array(preview.problems.prefix(8).enumerated()), id: \.offset) { index, problem in
                            if index > 0 || preview.duplicateCount > 0 { FormDivider() }
                            skippedLine(title: "Row \(problem.line)", detail: problem.reason)
                        }
                        if preview.problems.count > 8 {
                            FormDivider()
                            skippedLine(title: "\(preview.problems.count - 8) more rows", detail: "Couldn't be read.")
                        }
                    }
                }

                if count == 0 {
                    Text(preview.duplicateCount > 0 ? "Everything in this file is already in MoneyFlow." : "There's nothing in this file to import.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(20)
        }
        .primaryAction("Import \(count) \(count == 1 ? "transaction" : "transactions")", isEnabled: count > 0) {
            viewModel.importRows()
        }
    }

    private func summaryCard(_ preview: ImportPreview) -> some View {
        AppCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    IconBadge(systemName: "doc.text", size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(viewModel.fileName)
                            .font(.headline)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(dateRange(preview))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack {
                    figure("Money in", value: preview.income.formattedCurrency)
                    Spacer()
                    figure("Money out", value: preview.expenses.formattedCurrency)
                    Spacer()
                    figure("Rows", value: "\(preview.rows.count)")
                }
            }
        }
    }

    private func figure(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.headline, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private func dateRange(_ preview: ImportPreview) -> String {
        guard let first = preview.firstDate, let last = preview.lastDate else { return "No new transactions" }
        let style = Date.FormatStyle.dateTime.day().month(.abbreviated).year()
        return Calendar.current.isDate(first, inSameDayAs: last)
            ? first.formatted(style)
            : "\(first.formatted(style)) – \(last.formatted(style))"
    }

    private func currencyNotice(_ preview: ImportPreview) -> String? {
        let others = preview.currencies.subtracting([viewModel.appCurrency])
        guard !others.isEmpty else { return nil }
        return "This file uses \(others.sorted().joined(separator: ", ")). Amounts are imported as they are, in \(viewModel.appCurrency), without converting."
    }

    private func sampleRow(_ row: ImportRow, fallbackAccount: String) -> some View {
        let resolved = ImportRepository.resolved(row, fallbackAccount: fallbackAccount)
        return HStack(spacing: 12) {
            IconBadge(systemName: CategoryStyle.icon(for: resolved.category), size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(resolved.note.isEmpty ? resolved.category : resolved.note)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                Text("\(resolved.date.formatted(.dateTime.day().month(.abbreviated))) · \(resolved.category) · \(resolved.account)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(resolved.signedAmount > 0 && resolved.type != .transfer ? "+" + resolved.signedAmount.formattedCurrency : resolved.signedAmount.formattedCurrency)
                .font(.system(.callout, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(resolved.signedAmount >= 0 ? AppPalette.ink : .secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func skippedLine(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .fontWeight(.semibold)
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
