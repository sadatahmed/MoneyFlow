//
//  AccountHeaderCard.swift
//  MoneyFlow
//

import SwiftUI

/// Dark hero card at the top of an account's screen: balance and this month's flow.
struct AccountHeaderCard: View {
    @ObservedObject var account: Account
    let thisMonth: CashFlowTotals

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: account.accountType.icon)
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(.white.opacity(0.14)))
                Text(account.accountType.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
                if account.isDefault {
                    Text("Default")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.16)))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(account.accountType == .credit ? "Balance owed" : "Balance")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .textCase(.uppercase)
                Text((account.accountType == .credit ? abs(account.balance) : account.balance).formattedCurrency)
                    .font(.system(size: 36, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }

            HStack(spacing: 0) {
                flowStat("In this month", value: thisMonth.income, icon: "arrow.down.left")
                Rectangle().fill(.white.opacity(0.15)).frame(width: 1, height: 32)
                flowStat("Out this month", value: thisMonth.expense, icon: "arrow.up.right")
                    .padding(.leading, 16)
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(AppPalette.heroGradient, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: AppPalette.heroShadow, radius: 18, y: 10)
    }

    private func flowStat(_ title: String, value: Double, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.caption)
            }
            .foregroundStyle(.white.opacity(0.65))
            Text(value.formattedCurrency)
                .font(.system(.subheadline, weight: .bold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
