//
//  AccountBalanceCard.swift
//  MoneyFlow
//

import SwiftUI
import Charts

/// Net worth, with a donut chart of how the money splits across accounts.
struct BalanceCardView: View {
    let netWorth: Double
    let liabilities: Double
    let slices: [AccountData]

    var body: some View {
        AppCard {
            VStack(spacing: 18) {
                if slices.isEmpty {
                    totalLabel
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                } else {
                    DonutChartView(slices: slices) { totalLabel }
                        .frame(height: 210)
                    legend
                }

                if liabilities > 0 {
                    HStack {
                        Label("Owed on credit", systemImage: "creditcard")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(liabilities.formattedCurrency)
                            .fontWeight(.semibold)
                            .monospacedDigit()
                    }
                    .font(.subheadline)
                }
            }
        }
    }

    private var totalLabel: some View {
        VStack(spacing: 4) {
            Text("Net worth")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(netWorth.formattedCurrency)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(.horizontal, 40)
    }

    private var legend: some View {
        VStack(spacing: 10) {
            ForEach(Array(slices.enumerated()), id: \.element.id) { index, slice in
                HStack(spacing: 10) {
                    Circle()
                        .fill(AppPalette.shade(index, of: slices.count))
                        .frame(width: 10, height: 10)
                    Text(slice.name)
                        .font(.subheadline)
                        .lineLimit(1)
                    Spacer()
                    Text(slice.balance.formattedCurrency)
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                    Text("\(Int(slice.percentage.rounded()))%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 38, alignment: .trailing)
                }
            }
        }
    }
}

/// Monochrome donut: one grey per account, darkest for the largest balance.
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
    }
}
