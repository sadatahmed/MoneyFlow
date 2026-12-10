//
//  EmptyStateView.swift
//  MoneyFlow
//
//  Created by Sadat Ahmed on 20/11/24.
//

import SwiftUI

/// Full-screen "nothing here yet" message with an optional call to action.
struct EmptyStateView: View {
    let title: String
    let message: String
    /// An SF Symbol name.
    let systemImage: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 88, height: 88)
                .background(Circle().fill(AppPalette.muted))

            VStack(spacing: 8) {
                Text(title)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let actionTitle, let action {
                Button(action: action) {
                    Label(actionTitle, systemImage: "plus")
                        .padding(.horizontal, 8)
                }
                .buttonStyle(PrimaryButtonStyle())
                .fixedSize()
                .padding(.top, 4)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    EmptyStateView(
        title: "No Budgets Yet",
        message: "Set a spending limit for a category.",
        systemImage: "chart.pie",
        actionTitle: "Create Budget",
        action: {}
    )
}
