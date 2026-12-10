//
//  CashFlowTideCard.swift
//  MoneyFlow
//

import SwiftUI
import Charts

struct CashFlowTideCard: View {
    @Binding var period: FlowPeriod
    let buckets: [FlowBucket]
    @State private var selectedDate: Date?

    private var selectedBucket: FlowBucket? {
        guard let selectedDate else { return nil }
        return buckets.first { Calendar.current.isDate($0.date, equalTo: selectedDate, toGranularity: period.unit) }
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 16) {
                SectionHeader("Cash flow tide", subtitle: "Money in rises above the line, money out sinks below")

                PeriodSwitcher(selection: $period)

                summary

                chart
                    .frame(height: 210)

                HStack(spacing: 16) {
                    LegendSwatch(color: AppPalette.income, label: "In")
                    LegendSwatch(color: AppPalette.expense, label: "Out")
                    LegendSwatch(color: AppPalette.ink, label: "Running net", isLine: true)
                }
            }
        }
        .onChange(of: period) {
            selectedDate = nil
        }
    }

    /// Which period the chart covers, or the bar the finger is on.
    private var summary: some View {
        Text(selectedBucket.map { $0.date.formatted(period.selectionFormat) } ?? period.summaryLabel)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .animation(.snappy, value: selectedBucket?.id)
    }

    private var chart: some View {
        Chart {
            ForEach(buckets) { bucket in
                BarMark(
                    x: .value("Date", bucket.date, unit: period.unit),
                    y: .value("Amount", bucket.income),
                    width: .ratio(0.62)
                )
                .foregroundStyle(AppPalette.income.gradient)
                .cornerRadius(4)
                .opacity(barOpacity(for: bucket))

                BarMark(
                    x: .value("Date", bucket.date, unit: period.unit),
                    y: .value("Amount", -bucket.expense),
                    width: .ratio(0.62)
                )
                .foregroundStyle(AppPalette.expense.gradient)
                .cornerRadius(4)
                .opacity(barOpacity(for: bucket))
            }

            // The running-net line is drawn twice: a wide halo in the page colour,
            // then a thin ink line, so it stays readable where it crosses solid ink bars.
            ForEach(buckets) { bucket in
                LineMark(
                    x: .value("Date", bucket.date, unit: period.unit),
                    y: .value("Running net", bucket.cumulativeNet),
                    series: .value("Layer", "halo")
                )
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                .foregroundStyle(AppPalette.inverseInk)
            }

            ForEach(buckets) { bucket in
                LineMark(
                    x: .value("Date", bucket.date, unit: period.unit),
                    y: .value("Running net", bucket.cumulativeNet),
                    series: .value("Layer", "line")
                )
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round, dash: [5, 3]))
                .foregroundStyle(AppPalette.ink)
            }

            RuleMark(y: .value("Zero", 0))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .foregroundStyle(Color.secondary.opacity(0.5))

            if let selectedBucket {
                RuleMark(x: .value("Selected", selectedBucket.date, unit: period.unit))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(Color.secondary.opacity(0.6))
            }
        }
        .chartXSelection(value: $selectedDate)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: period.axisLabelCount)) { _ in
                AxisValueLabel(format: period.axisFormat, centered: true)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text(amount.compactAmount)
                    }
                }
            }
        }
        .animation(.snappy, value: period)
    }

    private func barOpacity(for bucket: FlowBucket) -> Double {
        guard let selectedBucket else { return 1 }
        return selectedBucket.id == bucket.id ? 1 : 0.35
    }
}

struct PeriodSwitcher: View {
    @Binding var selection: FlowPeriod
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(FlowPeriod.allCases) { period in
                Button {
                    withAnimation(.snappy) { selection = period }
                } label: {
                    Text(period.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selection == period ? AppPalette.inverseInk : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if selection == period {
                                Capsule()
                                    .fill(AppPalette.ink)
                                    .matchedGeometryEffect(id: "period", in: namespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }
}

struct LegendSwatch: View {
    let color: Color
    let label: String
    var isLine = false

    var body: some View {
        HStack(spacing: 6) {
            if isLine {
                HStack(spacing: 2) {
                    Capsule().fill(color).frame(width: 6, height: 2.5)
                    Capsule().fill(color).frame(width: 6, height: 2.5)
                }
            } else {
                RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 10, height: 10)
            }
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
