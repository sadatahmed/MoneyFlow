//
//  GoalComponents.swift
//  MoneyFlow
//

import SwiftUI

/// Icons a goal can have: things people save up for, taken from the category icon catalog.
/// Keys match the Android app, so a goal keeps its icon on every phone.
enum GoalIcons {
    static let defaultKey = "savings"

    private static let keys = [
        "flight", "luggage", "hotel", "laptop", "phone", "camera",
        "car", "bike", "home", "furniture", "school", "book",
        "jewellery", "party", "gift", "kids", "pets", "favorite",
        "fitness", "games", "music", "savings", "bank", "chart"
    ]

    static let options: [CategoryIconOption] = keys.compactMap { CategoryIconCatalog.option($0) }

    static func symbol(for key: String?) -> String {
        CategoryIconCatalog.option(key)?.symbol ?? "dollarsign.circle.fill"
    }
}

/// Dark card at the top of Goals, shaped like the Budgets one: a ring for how much is saved across every goal.
struct GoalsOverviewCard: View {
    let summary: GoalsSummary

    var body: some View {
        HStack(spacing: 20) {
            ProgressRing(fraction: summary.fraction, caption: "saved")
                .frame(width: 104, height: 104)

            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saved for goals")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.6))
                        .textCase(.uppercase)
                    Text(summary.totalSaved.formattedCurrency)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Text("of \(summary.totalTarget.formattedCurrency) · \(summary.countText)")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Label(
                    summary.allReached ? "Every goal reached" : "Save \(summary.monthlyNeeded.formattedCurrency) a month",
                    systemImage: summary.allReached ? "checkmark.circle.fill" : "calendar"
                )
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

/// One goal in the list: progress, when it's due and how much to put aside.
struct GoalCard: View {
    let progress: GoalProgress

    var body: some View {
        AppCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    IconBadge(systemName: GoalIcons.symbol(for: progress.goal.iconKey), size: 56)
                        .overlay(alignment: .topTrailing) {
                            if progress.isReached {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundStyle(AppPalette.ink)
                                    .background(Circle().fill(Color.secondarySystemGroupedBackground))
                                    .offset(x: 6, y: -6)
                            }
                        }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(progress.name)
                            .font(.headline)
                            .lineLimit(1)
                        Text(progress.scheduleText)
                            .font(.caption)
                            .foregroundStyle(progress.isOverdue ? AppPalette.warning : .secondary)
                    }
                    Spacer()
                    Text("\(Int((min(progress.fraction, 1) * 100).rounded()))%")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(progress.saved.formattedCurrency)
                            .font(.system(.title3, design: .rounded, weight: .bold))
                            .monospacedDigit()
                        Text("of \(progress.target.formattedCurrency)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    GoalProgressBar(fraction: progress.fraction)
                        .frame(height: 10)
                }

                HStack(spacing: 6) {
                    if progress.isReached {
                        AmountChip(text: "Goal reached", icon: "checkmark.circle.fill")
                    } else if progress.isOverdue {
                        AmountChip(text: "Save \(progress.remaining.formattedCurrency) to finish", icon: "exclamationmark.circle.fill")
                    } else {
                        AmountChip(text: "\(progress.perMonth.formattedCurrency) / month", icon: "calendar")
                        if let perYear = progress.perYear {
                            AmountChip(text: "\(perYear.formattedCurrency) / year", icon: nil)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Rounded progress bar. `onDark` draws it white for the dark hero card.
struct GoalProgressBar: View {
    let fraction: Double
    var onDark = false
    @State private var shown: Double = 0

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(onDark ? Color.white.opacity(0.18) : AppPalette.muted)
                if shown > 0 {
                    Capsule()
                        .fill(onDark ? Color.white : AppPalette.ink)
                        .frame(width: max(min(shown, 1) * proxy.size.width, proxy.size.height))
                }
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 0.5)) { shown = fraction } }
        .onChange(of: fraction) { _, newValue in withAnimation(.easeOut(duration: 0.5)) { shown = newValue } }
    }
}

/// Small grey pill, e.g. "৳20,000.00 / month".
struct AmountChip: View {
    let text: String
    let icon: String?

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
            }
            Text(text)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(AppPalette.muted, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
