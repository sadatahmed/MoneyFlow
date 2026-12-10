//
//  AccountCard.swift
//  MoneyFlow
//

import SwiftUI

/// One account type's accounts: a header with the subtotal, then the rows in one rounded card.
struct AccountGroupSection: View {
    let group: AccountGroup
    let sliceCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(group.type.title)
                    .fontWeight(.semibold)
                Spacer()
                Text(group.total.formattedCurrency)
                    .monospacedDigit()
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)

            VStack(spacing: 0) {
                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                    NavigationLink(value: item.account) {
                        AccountRow(item: item, sliceCount: sliceCount)
                    }
                    .buttonStyle(.plain)
                    if index < group.items.count - 1 {
                        Divider().padding(.leading, 68)
                    }
                }
            }
            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }
}

/// An account in the list: icon, name (with "Default"), its share of your money as text and a
/// bar in the same grey as its donut slice, and the balance. Opens the account's screen.
struct AccountRow: View {
    let item: AccountItem
    let sliceCount: Int

    private var account: Account { item.account }
    private var isOwed: Bool { account.balance < 0 }

    private var detail: String {
        if isOwed { return "Balance owed" }
        if item.share > 0 { return "\(Int((item.share * 100).rounded()))% of your money" }
        return "Empty"
    }

    private var barColor: Color {
        item.sliceIndex.map { AppPalette.shade($0, of: sliceCount) } ?? AppPalette.ink
    }

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(systemName: account.accountType.icon, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(account.wrappedName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppPalette.ink)
                        .lineLimit(1)
                    if account.isDefault { DefaultBadge() }
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(isOwed ? AppPalette.warning : .secondary)
                if item.share > 0 {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(AppPalette.muted)
                            Capsule().fill(barColor).frame(width: proxy.size.width * item.share)
                        }
                    }
                    .frame(height: 4)
                    .padding(.top, 4)
                }
            }
            Spacer(minLength: 8)
            Text(account.balance.formattedCurrency)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(isOwed ? AppPalette.warning : AppPalette.ink)
                .lineLimit(1)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

struct DefaultBadge: View {
    var body: some View {
        Text("Default")
            .font(.caption2.weight(.bold))
            .foregroundStyle(AppPalette.inverseInk)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(AppPalette.ink))
    }
}
