//
//  TransactionRow.swift
//  MoneyFlow
//

import SwiftUI

/// One transaction in a list: category icon, then the category as the title, the note under it
/// and the account as a small tag; signed amount and time on the right.
/// Used everywhere transactions are listed so they always look the same.
struct TransactionRow: View {
    @ObservedObject var transaction: Transaction
    /// Lists grouped by day already show the date in the section header, so they show the time instead.
    var showsDate = true
    /// Off on an account's own screen, where every row is that account's; transfers keep their "From → To" tag there.
    var showsAccount = true
    var iconSize: CGFloat = 56

    private var amountColor: Color {
        transaction.amount >= 0 && !transaction.isTransferEntry ? AppPalette.ink : .secondary
    }

    private var accountTag: String? {
        guard let tag = transaction.accountTag, showsAccount || transaction.isAccountTransfer else { return nil }
        return tag
    }

    private var repeatTag: String? {
        transaction.recurring.map { "Repeats \($0.wrappedFrequency.displayName.lowercased())" }
    }

    private var whenText: String {
        showsDate ? RelativeDay.label(for: transaction.wrappedDate) : transaction.timeText
    }

    var body: some View {
        HStack(spacing: 14) {
            IconBadge(
                systemName: CategoryStyle.icon(for: transaction.wrappedCategory),
                size: iconSize,
                largeGlyph: true,
                badge: transaction.recurring != nil ? "repeat" : nil
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.rowTitle)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                if let note = transaction.rowNote {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if accountTag != nil || repeatTag != nil {
                    HStack(spacing: 5) {
                        if let accountTag {
                            RowTag(
                                text: accountTag,
                                icon: transaction.isAccountTransfer ? "arrow.left.arrow.right" : (transaction.account?.accountType.icon ?? "building.columns")
                            )
                        }
                        if let repeatTag {
                            RowTag(text: repeatTag, icon: nil)
                        }
                    }
                    .padding(.top, 3)
                }
            }

            Spacer(minLength: 10)

            VStack(alignment: .trailing, spacing: 3) {
                Text(transaction.signedAmountText)
                    .font(.system(.callout, design: .rounded, weight: .bold))
                    .foregroundStyle(amountColor)
                    .monospacedDigit()
                    .lineLimit(1)
                Text(whenText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Small grey tag under the title, e.g. the account or "Repeats monthly".
private struct RowTag: View {
    let text: String
    let icon: String?

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(AppPalette.ink)
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(AppPalette.muted, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

/// "Today", "Yesterday", or a short date.
enum RelativeDay {
    static func label(for date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if calendar.isDate(date, equalTo: Date(), toGranularity: .year) {
            return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        }
        return date.formatted(.dateTime.day().month(.abbreviated).year())
    }
}
