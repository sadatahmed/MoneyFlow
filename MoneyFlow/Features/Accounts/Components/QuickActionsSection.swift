//
//  QuickActionsSection.swift
//  MoneyFlow
//

import SwiftUI

/// The Accounts tab's action bar, in one slim card divided into thirds: Transfer, an animated
/// "Balances" tile showing how money is spread across accounts, and New Account.
struct QuickActionsSection: View {
    let canTransfer: Bool
    let slices: [AccountData]
    let onTransfer: () -> Void
    let onAddAccount: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ActionBarItem(title: "Transfer", icon: "arrow.left.arrow.right", action: onTransfer)
                .disabled(!canTransfer)
            separator
            BalancesTile(slices: slices)
            separator
            ActionBarItem(title: "New Account", icon: "building.columns", action: onAddAccount)
        }
        .padding(.vertical, 4)
        .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var separator: some View {
        Rectangle()
            .fill(Color(UIColor.separator))
            .frame(width: 0.5)
            .padding(.vertical, 10)
    }
}

private struct ActionBarItem: View {
    let title: String
    let icon: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                IconBadge(systemName: icon, size: 36, filled: true)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(PressableButtonStyle())
    }
}

/// One bar per account on the solid tile, its height the account's share relative to the
/// largest, darkest-first like the donut. The bars rise in turn, hold, then settle and repeat.
/// Not a button: VoiceOver reads "Balances" and each account's share.
private struct BalancesTile: View {
    let slices: [AccountData]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen = false

    /// Most bars the tile shows; smaller accounts beyond this are left out.
    private static let maxBars = 5

    private var bars: [AccountData] { Array(slices.prefix(Self.maxBars)) }

    private var baselineWidth: CGFloat {
        let count = bars.count
        return CGFloat(4 * count + 3 * max(count - 1, 0) + 6)
    }

    private var spokenLabel: String {
        let parts: [String] = bars.map { slice in "\(slice.name) \(Int(slice.percentage.rounded()))%" }
        return "Balances: " + parts.joined(separator: ", ")
    }

    var body: some View {
        let largest: Double = max(bars.map(\.percentage).max() ?? 1, 1)
        VStack(spacing: 6) {
            VStack(spacing: 2) {
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(Array(bars.enumerated()), id: \.element.id) { index, slice in
                        bar(index: index, height: max(3, 18 * slice.percentage / largest))
                    }
                }
                .frame(height: 18, alignment: .bottom)
                // A thin baseline under the bars makes them read as a small chart, not a pause icon.
                RoundedRectangle(cornerRadius: 1)
                    .fill(AppPalette.onBadge.opacity(0.35))
                    .frame(width: baselineWidth, height: 1.5)
            }
            .frame(width: 36, height: 36)
            .background(RoundedRectangle(cornerRadius: 36 * 0.31, style: .continuous).fill(AppPalette.badgeFill))

            Text("Balances")
                .font(.caption.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .onAppear { risen = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
    }
}

private extension BalancesTile {
    func bar(index: Int, height: Double) -> some View {
        let count = Double(bars.count)
        let fade: Double = bars.count == 1 ? 1 : 1 - 0.6 * Double(index) / (count - 1)
        let motion: Animation? = reduceMotion
            ? nil
            : Animation.easeInOut(duration: 1.1).repeatForever(autoreverses: true).delay(0.25 * Double(index))
        return RoundedRectangle(cornerRadius: 2)
            .fill(AppPalette.onBadge.opacity(fade))
            .frame(width: 4, height: CGFloat(height))
            .scaleEffect(x: 1, y: reduceMotion || risen ? 1 : 0.15, anchor: .bottom)
            .animation(motion, value: risen)
    }
}

/// Larger stand-alone action tile, used on an account's own screen (Income / Expense / Transfer).
struct QuickActionButton: View {
    let title: String
    let icon: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                IconBadge(systemName: icon, size: 44, filled: true)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(PressableButtonStyle())
    }
}
