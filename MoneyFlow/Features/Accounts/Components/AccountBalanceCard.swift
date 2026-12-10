//
//  AccountBalanceCard.swift
//  MoneyFlow
//

import SwiftUI
import Charts

/// Net worth at a glance: the total on the left and a small donut of how it splits across
/// accounts on the right. The list below names each slice, so there is no legend here.
struct NetWorthCard: View {
    let netWorth: Double
    let liabilities: Double
    let accountCount: Int
    let slices: [AccountData]

    private var countText: String { "Across \(accountCount) account\(accountCount == 1 ? "" : "s")" }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Net worth")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(netWorth.formattedCurrency)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Text(countText)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    if !slices.isEmpty {
                        DonutChartView(slices: slices) { EmptyView() }
                            .frame(width: 96, height: 96)
                    }
                }

                if liabilities > 0 {
                    HStack(spacing: 8) {
                        Image(systemName: "creditcard")
                            .font(.system(size: 14))
                        Text("Owed on credit")
                        Spacer()
                        Text(liabilities.formattedCurrency)
                            .fontWeight(.semibold)
                            .monospacedDigit()
                            .foregroundStyle(AppPalette.ink)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Net worth \(netWorth.formattedCurrency), \(countText.lowercased())")
    }
}

/// Monochrome donut: one grey per account (`AppPalette.shade`), darkest for the largest balance.
struct DonutChartView<Center: View>: View {
    let slices: [AccountData]
    @ViewBuilder let center: () -> Center

    var body: some View {
        Chart(Array(slices.enumerated()), id: \.element.id) { index, slice in
            SectorMark(
                angle: .value("Balance", slice.balance),
                innerRadius: .ratio(0.78),
                angularInset: slices.count > 1 ? 2 : 0
            )
            .cornerRadius(8)
            .foregroundStyle(AppPalette.shade(index, of: slices.count))
        }
        .chartLegend(.hidden)
        .chartBackground { proxy in
            GeometryReader { geometry in
                if let plotFrame = proxy.plotFrame {
                    let frame = geometry[plotFrame]
                    center()
                        .position(x: frame.midX, y: frame.midY)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
