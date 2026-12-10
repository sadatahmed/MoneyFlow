//
//  BudgetCard.swift
//  MoneyFlow
//

import SwiftUI

/// One budget's progress for its current period.
///
/// The bar's tick marks how far through the period today is: a fill past the tick means
/// spending is running ahead of the calendar.
struct BudgetCard: View {
    let progress: BudgetProgress

    private var isOver: Bool { progress.status == .overBudget }

    var body: some View {
        AppCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    IconBadge(
                        systemName: CategoryStyle.icon(for: progress.category),
                        size: 56,
                        largeGlyph: true,
                        badge: isOver ? "exclamationmark" : nil,
                        badgeColor: AppPalette.warning
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(progress.category)
                            .font(.headline)
                        Text("\(progress.period.title) · \(daysLeftText)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    StatusBadge(status: progress.status)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(progress.spent.formattedCurrency)
                            .font(.system(.title3, design: .rounded, weight: .bold))
                            .monospacedDigit()
                        Text("of \(progress.limit.formattedCurrency)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int((progress.fraction * 100).rounded()))%")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isOver ? AppPalette.warning : .secondary)
                            .monospacedDigit()
                    }
                    PaceBar(fraction: progress.fraction, timeFraction: progress.timeFraction, isOver: isOver)
                        .frame(height: 10)
                }

                HStack(spacing: 0) {
                    stat(isOver ? "Over by" : "Left", value: abs(progress.remaining))
                    Divider().frame(height: 28)
                    stat("Per day", value: progress.safeDailySpend)
                    Divider().frame(height: 28)
                    stat("Projected", value: progress.projected)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var daysLeftText: String {
        switch progress.daysLeft {
        case 0: return "resets tomorrow"
        case 1: return "last day"
        default: return "\(progress.daysLeft) days left"
        }
    }

    private func stat(_ title: String, value: Double) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            Text(value.formattedCurrency)
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Progress bar with a tick for "where you should be by today".
struct PaceBar: View {
    let fraction: Double
    let timeFraction: Double
    let isOver: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(AppPalette.muted)
                Capsule()
                    .fill(isOver ? AppPalette.warning : AppPalette.ink)
                    .frame(width: max(min(fraction, 1) * width, fraction > 0 ? 10 : 0))
                Rectangle()
                    .fill(AppPalette.inverseInk)
                    .frame(width: 2, height: proxy.size.height + 6)
                    .overlay(Rectangle().stroke(AppPalette.ink.opacity(0.35), lineWidth: 0.5))
                    .offset(x: min(timeFraction, 1) * width - 1)
            }
        }
        .animation(.easeOut(duration: 0.5), value: fraction)
        .accessibilityHidden(true)
    }
}

struct StatusBadge: View {
    let status: BudgetProgress.Status

    var body: some View {
        Text(status.title)
            .font(.caption2.weight(.bold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(background))
    }

    private var foreground: Color {
        switch status {
        case .overBudget: return .white
        case .nearLimit: return AppPalette.inverseInk
        case .aheadOfPace: return AppPalette.ink
        case .onTrack: return AppPalette.ink
        }
    }

    private var background: Color {
        switch status {
        case .overBudget: return AppPalette.warning
        case .nearLimit: return AppPalette.ink
        case .aheadOfPace: return AppPalette.ink.opacity(0.14)
        case .onTrack: return AppPalette.muted
        }
    }
}
