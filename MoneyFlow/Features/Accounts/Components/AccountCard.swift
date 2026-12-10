//
//  AccountCard.swift
//  MoneyFlow
//

import SwiftUI

/// Tile for one account in the Accounts grid.
struct AccountCard: View {
    @ObservedObject var account: Account

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                IconBadge(systemName: account.accountType.icon, size: 40)
                Spacer()
                if account.isDefault {
                    Text("Default")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppPalette.inverseInk)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(AppPalette.ink))
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(account.wrappedName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(account.accountType.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(account.balance.formattedCurrency)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(account.balance < 0 ? AppPalette.warning : .primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 10, y: 5)
        .accessibilityElement(children: .combine)
    }
}
