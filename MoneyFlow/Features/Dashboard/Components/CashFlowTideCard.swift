//
//  CashFlowTideCard.swift
//  MoneyFlow
//

import SwiftUI
import Charts

/// Diverging bars per day or month: income rises above the zero line, spending sinks below it,
/// with the running net drawn across them. Tap or drag across the chart to inspect one bucket.
struct CashFlowTideCard: View {
    @Binding var period: FlowPeriod
    let buckets: [FlowBucket]
    /// The tapped or dragged-to bar. It stays selected until the same bar is tapped again.
    @State private var selectedIndex: Int?
    /// 0…1. Bars grow out of the zero line when the period changes.
    @State private var grow: Double = 1
    /// Set once a drag has moved far enough to tell a sideways scrub from a vertical scroll.
    @State private var dragAxis: Axis?

    /// The spring the bars and the period thumb use (damping 0.85, medium-low stiffness).
    static let spring = Animation.spring(response: 0.31, dampingFraction: 0.85)

    private var selectedBucket: FlowBucket? {
        guard let selectedIndex, buckets.indices.contains(selectedIndex) else { return nil }
        return buckets[selectedIndex]
    }

    /// Switching period clears the selection and replays the bars' growth from the zero line.
    private var periodSelection: Binding<FlowPeriod> {
        Binding(
            get: { period },
            set: { newValue in
                guard newValue != period else { return }
                selectedIndex = nil
                grow = 0
                period = newValue
                // A separate update, so the new bars are first drawn flat and then spring up.
                DispatchQueue.main.async {
                    withAnimation(Self.spring) { grow = 1 }
                }
            }
        )
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 16) {
                SectionHeader("Cash flow tide", subtitle: "Money in rises above the line, money out sinks below")

                PeriodSwitcher(selection: periodSelection)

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
            selectedIndex = nil
        }
    }

    /// "Last 7 days", or the date of the bar the person tapped.
    private var summary: some View {
        Text(selectedBucket.map { $0.date.formatted(period.selectionFormat) } ?? period.summaryLabel)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    private var chart: some View {
        let axis = TideAxis(buckets: buckets)
        let progress = grow
        return Chart {
            ForEach(Array(buckets.enumerated()), id: \.element.id) { index, bucket in
                BarMark(
                    x: .value("Date", bucket.date, unit: period.unit),
                    y: .value("Amount", bucket.income * progress),
                    width: .ratio(0.62)
                )
                .foregroundStyle(AppPalette.income.gradient)
                .cornerRadius(4)
                .opacity(barOpacity(at: index))

                BarMark(
                    x: .value("Date", bucket.date, unit: period.unit),
                    y: .value("Amount", -bucket.expense * progress),
                    width: .ratio(0.62)
                )
                .foregroundStyle(AppPalette.expense.gradient)
                .cornerRadius(4)
                .opacity(barOpacity(at: index))
            }

            // The running-net line is drawn twice: a wide halo in the page colour,
            // then a thin ink line, so it stays readable where it crosses solid ink bars.
            ForEach(buckets) { bucket in
                LineMark(
                    x: .value("Date", bucket.date, unit: period.unit),
                    y: .value("Running net", bucket.cumulativeNet * progress),
                    series: .value("Layer", "halo")
                )
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                .foregroundStyle(AppPalette.inverseInk)
            }

            ForEach(buckets) { bucket in
                LineMark(
                    x: .value("Date", bucket.date, unit: period.unit),
                    y: .value("Running net", bucket.cumulativeNet * progress),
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
        // The axis comes from the real figures, so it stays put while the bars grow.
        .chartYScale(domain: axis.low...axis.high)
        .chartXAxis {
            AxisMarks(values: xLabelDates) { _ in
                AxisValueLabel(format: period.axisFormat, anchor: .top)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: axis.ticks) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                    .foregroundStyle(Color.secondary.opacity(0.45))
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text(amount.compactAmount)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                let plot = proxy.plotFrame.map { geo[$0] } ?? .zero
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    // A tap selects a bar; tapping the selected bar again clears it.
                    .onTapGesture { location in
                        let index = bucketIndex(atX: location.x, in: plot)
                        selectedIndex = index == selectedIndex ? nil : index
                    }
                    // A sideways drag scrubs across the bars; a vertical one is left to the scroll view.
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 10)
                            .onChanged { value in
                                if dragAxis == nil {
                                    let isSideways = abs(value.translation.width) > abs(value.translation.height)
                                    dragAxis = isSideways ? .horizontal : .vertical
                                }
                                guard dragAxis == .horizontal else { return }
                                selectedIndex = bucketIndex(atX: value.location.x, in: plot)
                            }
                            .onEnded { _ in dragAxis = nil }
                    )
            }
        }
    }

    /// The middle of every n-th bucket, so each label sits centred under its bar
    /// (about `axisLabelCount` labels in all).
    private var xLabelDates: [Date] {
        let stride = max(1, Int((Double(buckets.count) / Double(period.axisLabelCount)).rounded(.up)))
        let calendar = Calendar.current
        return buckets.enumerated().compactMap { index, bucket in
            guard index % stride == 0,
                  let next = calendar.date(byAdding: period.unit, value: 1, to: bucket.date) else { return nil }
            return bucket.date.addingTimeInterval(next.timeIntervalSince(bucket.date) / 2)
        }
    }

    /// The bucket under `x`, clamped to the first and last bar.
    private func bucketIndex(atX x: CGFloat, in plot: CGRect) -> Int? {
        guard !buckets.isEmpty, plot.width > 0 else { return nil }
        let band = plot.width / CGFloat(buckets.count)
        let index = Int(((x - plot.minX) / band).rounded(.down))
        return min(max(index, 0), buckets.count - 1)
    }

    private func barOpacity(at index: Int) -> Double {
        guard let selectedIndex else { return 1 }
        return selectedIndex == index ? 1 : 0.35
    }
}

/// Y-axis domain and tick values, rounded to "nice" steps (1, 2 or 5 × a power of ten).
private struct TideAxis {
    let low: Double
    let high: Double
    let ticks: [Double]

    init(buckets: [FlowBucket], desiredTicks: Int = 4) {
        var low = 0.0
        var high = 0.0
        for bucket in buckets {
            low = min(low, min(-bucket.expense, bucket.cumulativeNet))
            high = max(high, max(bucket.income, bucket.cumulativeNet))
        }
        if high - low <= 0 { high = low + 100 }
        let step = Self.niceStep((high - low) / Double(desiredTicks))
        let start = (low / step).rounded(.down) * step
        let end = (high / step).rounded(.up) * step
        let count = Int(((end - start) / step).rounded())
        let first = (start / step).rounded()
        self.low = start
        self.high = end
        self.ticks = (0...max(count, 0)).map { (first + Double($0)) * step }
    }

    private static func niceStep(_ raw: Double) -> Double {
        let base = pow(10, (log10(raw)).rounded(.down))
        let fraction = raw / base
        let nice: Double
        switch fraction {
        case ...1: nice = 1
        case ...2: nice = 2
        case ...5: nice = 5
        default: nice = 10
        }
        return nice * base
    }
}

/// Week / Month / Year capsule switcher with a sliding ink thumb.
struct PeriodSwitcher: View {
    @Binding var selection: FlowPeriod
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(FlowPeriod.allCases) { period in
                Button {
                    selection = period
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
        // Only the thumb and labels animate; the chart replays its own growth.
        .animation(CashFlowTideCard.spring, value: selection)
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
