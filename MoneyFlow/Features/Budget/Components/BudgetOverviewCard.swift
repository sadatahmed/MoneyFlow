//
//  BudgetOverviewCard.swift
//  MoneyFlow
//

import SwiftUI

/// Dark hero card summarising every budget: a ring for how much is used, and what's left.
struct BudgetOverviewCard: View {
    let summary: BudgetSummary

    var body: some View {
        HStack(spacing: 20) {
            ProgressRing(fraction: summary.usedFraction)
                .frame(width: 104, height: 104)

            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Left to spend")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.6))
                        .textCase(.uppercase)
                    Text(summary.remaining.formattedCurrency)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Text("\(summary.totalSpent.formattedCurrency) of \(summary.totalLimit.formattedCurrency)")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Label(summary.headline, systemImage: summary.needsAttention ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(AppPalette.heroGradient, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: AppPalette.heroShadow, radius: 18, y: 10)
    }
}

/// White ring on the dark hero surface, animating to `fraction`, with "62% used" (or another caption) inside.
struct ProgressRing: View {
    let fraction: Double
    var caption = "used"
    @State private var shown: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.15), lineWidth: 12)
            Circle()
                .trim(from: 0, to: min(shown, 1))
                .stroke(.white, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(Int((fraction * 100).rounded()))%")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .monospacedDigit()
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) { shown = fraction }
        }
        .onChange(of: fraction) { _, newValue in
            withAnimation(.easeOut(duration: 0.6)) { shown = newValue }
        }
        .accessibilityElement(children: .combine)
    }
}
