//
//  TransactionListComponents.swift
//  MoneyFlow
//

import SwiftUI

/// Day-grouped sections of transactions, for use inside a `List`.
/// Tapping a row calls `onSelect`; swipe-to-delete is offered when `onDelete` is given.
struct TransactionDaySections: View {
    let groups: [(date: Date, transactions: [Transaction])]
    let onSelect: (Transaction) -> Void
    var onDelete: ((Transaction) -> Void)?
    /// Off on an account's own screen (see `TransactionRow.showsAccount`).
    var showsAccount = true

    var body: some View {
        ForEach(groups, id: \.date) { group in
            Section {
                ForEach(group.transactions) { transaction in
                    Button { onSelect(transaction) } label: {
                        TransactionRow(transaction: transaction, showsDate: false, showsAccount: showsAccount)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        if let onDelete {
                            Button(role: .destructive) { onDelete(transaction) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            } header: {
                DayHeader(date: group.date, transactions: group.transactions)
            }
        }
    }
}

/// Section header: the day, and that day's net cash flow.
struct DayHeader: View {
    let date: Date
    let transactions: [Transaction]

    var body: some View {
        let net = transactions.cashFlow().net
        HStack {
            Text(Self.title(for: date))
            Spacer()
            if net != 0 {
                Text((net > 0 ? "+" : "") + net.formattedCurrency)
                    .monospacedDigit()
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
        .textCase(nil)
    }
}

extension DayHeader {
    /// "Today · Wed 9 Dec", "Yesterday · Tue 8 Dec", "Mon 1 Dec", or with the year when it isn't this year.
    static func title(for date: Date, calendar: Calendar = .current) -> String {
        let sameYear = calendar.isDate(date, equalTo: Date(), toGranularity: .year)
        let day = date.appFormatted(sameYear ? "EEE d MMM" : "EEE d MMM yyyy")
        if calendar.isDateInToday(date) { return "Today · \(day)" }
        if calendar.isDateInYesterday(date) { return "Yesterday · \(day)" }
        return day
    }
}

/// "‹ December 2026 ›": steps through months. While searching it shows "All months" instead.
struct MonthSwitcher: View {
    let title: String
    let canGoBack: Bool
    let canGoForward: Bool
    let isSearching: Bool
    let onBack: () -> Void
    let onForward: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.left", label: "Previous month", enabled: canGoBack && !isSearching, action: onBack)
            Text(isSearching ? "All months" : title)
                .font(.callout.weight(.semibold))
                .foregroundStyle(AppPalette.ink)
                .frame(maxWidth: .infinity)
                .contentTransition(.opacity)
            arrow("chevron.right", label: "Next month", enabled: canGoForward && !isSearching, action: onForward)
        }
        .padding(.horizontal, 6)
        .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func arrow(_ icon: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(enabled ? AppPalette.ink : Color(UIColor.tertiaryLabel))
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}

/// Money in, money out and what's left, with a thin bar splitting in against out.
struct MonthSummaryCard: View {
    let totals: CashFlowTotals

    var body: some View {
        // "Over" already says it's negative, so the amount carries no minus sign.
        let leftText = abs(totals.net).formattedCurrency
        VStack(spacing: 12) {
            HStack(alignment: .top) {
                figure("Money in", "+" + totals.income.formattedCurrency, alignment: .leading)
                figure("Money out", "−" + totals.expense.formattedCurrency, alignment: .center)
                figure(totals.net < 0 ? "Over" : "Left", leftText, alignment: .trailing)
            }
            GeometryReader { proxy in
                let total = totals.income + totals.expense
                let gap: CGFloat = 3
                let inWidth = total > 0 ? (proxy.size.width - gap) * totals.income / total : 0
                HStack(spacing: total > 0 && totals.income > 0 && totals.expense > 0 ? gap : 0) {
                    if total <= 0 {
                        Capsule().fill(AppPalette.muted)
                    } else {
                        if totals.income > 0 { Capsule().fill(AppPalette.ink).frame(width: inWidth) }
                        if totals.expense > 0 { Capsule().fill(AppPalette.ink.opacity(0.3)) }
                    }
                }
            }
            .frame(height: 6)
        }
        .padding(16)
        .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Money in \(totals.income.formattedCurrency), money out \(totals.expense.formattedCurrency), \(totals.net < 0 ? "over by" : "left") \(leftText)")
    }

    private func figure(_ label: String, _ value: String, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.subheadline, weight: .bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }
}

/// Search box that sits in the page (rather than the navigation bar), like the Android app.
/// `prominentIcon` draws a larger, darker magnifier for screens built around search.
struct InlineSearchField: View {
    @Binding var text: String
    let prompt: String
    var prominentIcon = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: prominentIcon ? 20 : 17, weight: .medium))
                .foregroundStyle(prominentIcon ? AppPalette.ink : .secondary)
            TextField(prompt, text: $text)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Capsule().fill(AppPalette.muted))
    }
}

/// A full-screen list of transactions grouped by day, with details on tap.
/// Used by the Dashboard's "See all" screen.
struct TransactionsListView: View {
    let transactions: [(date: Date, transactions: [Transaction])]
    @State private var selected: Transaction?

    var body: some View {
        List {
            if transactions.isEmpty {
                Section {
                    PlaceholderView(icon: "tray", message: "Transactions you add appear here.")
                        .listRowBackground(Color.clear)
                }
            }
            TransactionDaySections(groups: transactions) { selected = $0 }
        }
        .listStyle(.insetGrouped)
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: $selected) { TransactionDetailSheet(transaction: $0) }
    }
}
