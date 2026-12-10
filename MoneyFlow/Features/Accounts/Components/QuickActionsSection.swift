//
//  QuickActionsSection.swift
//  MoneyFlow
//

import SwiftUI

/// The three most common actions on the Accounts tab.
struct QuickActionsSection: View {
    let canTransfer: Bool
    let onAddTransaction: () -> Void
    let onTransfer: () -> Void
    let onAddAccount: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            QuickActionButton(title: "Add Entry", icon: "plus", action: onAddTransaction)
            QuickActionButton(title: "Transfer", icon: "arrow.left.arrow.right", action: onTransfer)
                .disabled(!canTransfer)
            QuickActionButton(title: "New Account", icon: "building.columns", action: onAddAccount)
        }
    }
}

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
