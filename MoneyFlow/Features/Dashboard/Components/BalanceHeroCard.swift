//
//  BalanceHeroCard.swift
//  MoneyFlow
//

import SwiftUI
import Charts

struct BalanceHeroCard: View {
    let stats: DashboardStats

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 0) {
                Image(systemName: "banknote.fill")
                    .font(.system(size: 21))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer().frame(width: 6)
                Text("Total balance")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(stats.accountCount == 1 ? "1 account" : "\(stats.accountCount) accounts")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.18), in: Capsule())
            }

            Text(stats.totalBalance.formattedCurrency)
                .font(.system(size: 40, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            NetChangeChip(net: stats.monthNet)

            VStack(spacing: 4) {
                BalanceSparkline(points: stats.balanceSeries)
                    .frame(height: 64)
                HStack {
                    Text("30 days ago")
                    Spacer()
                    Text("Today")
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.6))
            }

            FlowSplitBar(income: stats.monthIncome, expense: stats.monthExpense)
        }
        .padding(20)
        .background {
            ZStack {
                LinearGradient(colors: AppPalette.heroColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(.white.opacity(0.10))
                    .frame(width: 240, height: 240)
                    .offset(x: 150, y: -120)
                Circle()
                    .fill(.white.opacity(0.07))
                    .frame(width: 180, height: 180)
                    .offset(x: -160, y: 140)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: AppPalette.heroShadow, radius: 20, y: 10)
    }
}

struct NetChangeChip: View {
    let net: Double

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: net >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 18, weight: .semibold))
            Text((net > 0 ? "+" : "") + net.formattedCurrency)
                .monospacedDigit()
            Text("this month")
                .foregroundStyle(.white.opacity(0.7))
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.white.opacity(0.16), in: Capsule())
    }
}

struct BalanceSparkline: View {
    let points: [BalancePoint]

    private var domain: ClosedRange<Double> {
        let values = points.map(\.balance)
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        let padding = max((high - low) * 0.2, max(abs(high) * 0.02, 1))
        return (low - padding)...(high + padding)
    }

    var body: some View {
        let floor = domain.lowerBound
        Chart {
            ForEach(points) { point in
                AreaMark(
                    x: .value("Day", point.date),
                    yStart: .value("Floor", floor),
                    yEnd: .value("Balance", point.balance)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(
                    LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0)], startPoint: .top, endPoint: .bottom)
                )

                LineMark(x: .value("Day", point.date), y: .value("Balance", point.balance))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .foregroundStyle(.white)
            }
            if let last = points.last {
                PointMark(x: .value("Day", last.date), y: .value("Balance", last.balance))
                    .symbolSize(70)
                    .foregroundStyle(.white)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: domain)
        .chartLegend(.hidden)
    }
}

struct FlowSplitBar: View {
    let income: Double
    let expense: Double

    private let incomeTint = Color.white
    private let expenseTint = Color.white.opacity(0.4)

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .bottom) {
                FlowFigure(title: "Income", amount: income, icon: "arrow.down.left", tint: incomeTint, alignment: .leading)
                Spacer()
                FlowFigure(title: "Spent", amount: expense, icon: "arrow.up.right", tint: expenseTint, alignment: .trailing)
            }

            GeometryReader { geo in
                let total = income + expense
                let share = total > 0 ? income / total : 0.5
                let incomeWidth = max((geo.size.width - 4) * share, total > 0 && income == 0 ? 0 : 6)
                HStack(spacing: 4) {
                    if incomeWidth > 0 {
                        Capsule()
                            .fill(total > 0 ? incomeTint : .white.opacity(0.25))
                            .frame(width: incomeWidth)
                    }
                    Capsule()
                        .fill(total > 0 ? expenseTint : .white.opacity(0.25))
                }
            }
            .frame(height: 8)
        }
        .padding(14)
        .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct FlowFigure: View {
    let title: String
    let amount: Double
    let icon: String
    let tint: Color
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(tint)
            Text(amount.formattedCurrency)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
        }
    }
}
