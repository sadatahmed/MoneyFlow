//
//  WeekdayRhythmCard.swift
//  MoneyFlow
//

import SwiftUI

struct WeekdayRhythmCard: View {
    let values: [WeekdayValue]
    @State private var progress: CGFloat = 0

    private var peak: WeekdayValue? {
        guard let top = values.max(by: { $0.average < $1.average }), top.average > 0 else { return nil }
        return top
    }

    private var quietest: WeekdayValue? {
        values.min(by: { $0.average < $1.average })
    }

    private var noSpendWeekdays: Int {
        values.filter { $0.average == 0 }.count
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader("Weekly rhythm", subtitle: "Average spend per weekday · last 12 weeks")

                if let peak {
                    HStack(spacing: 12) {
                        RadarChart(
                            values: values.map(\.average),
                            labels: values.map(\.short),
                            highlight: values.firstIndex { $0.id == peak.id },
                            progress: progress
                        )
                        .frame(width: 190, height: 190)

                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Big-spend day")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(peak.full + "s")
                                    .font(.system(.title3, weight: .bold))
                                    .foregroundStyle(AppPalette.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                Text("≈ \(peak.average.formattedCurrency) avg")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Divider()
                            if noSpendWeekdays > 1 {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Spend-free days")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    Text("\(noSpendWeekdays) of 7 weekdays")
                                        .font(.system(.subheadline, weight: .bold))
                                        .foregroundStyle(AppPalette.ink)
                                }
                            } else if let quietest {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Quietest day")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    Text(quietest.full + "s")
                                        .font(.system(.subheadline, weight: .bold))
                                        .foregroundStyle(AppPalette.ink)
                                }
                            }
                        }
                    }
                } else {
                    PlaceholderView(icon: "hexagon", message: "Your weekly rhythm appears once you log expenses")
                }
            }
        }
        // The polygon springs out from the centre when the chart first appears.
        .onAppear { if peak != nil { growPolygon() } }
        .onChange(of: peak != nil) { _, hasChart in
            if hasChart { growPolygon() }
        }
    }

    private func growPolygon() {
        guard progress < 1 else { return }
        withAnimation(.spring(duration: 0.9, bounce: 0.25)) { progress = 1 }
    }
}

struct RadarChart: View {
    let values: [Double]
    let labels: [String]
    let highlight: Int?
    let progress: CGFloat

    var body: some View {
        GeometryReader { geo in
            let radius = min(geo.size.width, geo.size.height) / 2 - 20
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let maxValue = values.max() ?? 0
            let scales = values.map { maxValue > 0 ? CGFloat(max($0 / maxValue, 0.06)) : 0 }
            let diameter = radius * 2

            ZStack {
                RadarGrid(sides: values.count, rings: 4)
                    .stroke(Color.primary.opacity(0.09), lineWidth: 1)
                    .frame(width: diameter, height: diameter)
                    .position(center)

                RadarPolygon(scales: scales, progress: progress)
                    .fill(
                        LinearGradient(
                            colors: [AppPalette.ink.opacity(0.24), AppPalette.ink.opacity(0.06)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: diameter, height: diameter)
                    .position(center)

                RadarPolygon(scales: scales, progress: progress)
                    .stroke(AppPalette.ink, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                    .frame(width: diameter, height: diameter)
                    .position(center)

                if let highlight, highlight < scales.count {
                    let point = RadarGeometry.points(count: scales.count, radius: radius * progress, center: center, scales: scales)[highlight]
                    Circle()
                        .fill(AppPalette.ink)
                        .frame(width: 11, height: 11)
                        .overlay(Circle().stroke(AppPalette.inverseInk, lineWidth: 2))
                        .position(point)
                }

                ForEach(labels.indices, id: \.self) { index in
                    let point = RadarGeometry.points(count: labels.count, radius: radius + 12, center: center)[index]
                    Text(labels[index])
                        .font(.system(size: 10, weight: index == highlight ? .bold : .medium))
                        .foregroundStyle(index == highlight ? Color.primary : Color.secondary)
                        .fixedSize()
                        .position(point)
                }
            }
        }
    }
}

enum RadarGeometry {
    static func points(count: Int, radius: CGFloat, center: CGPoint, scales: [CGFloat]? = nil) -> [CGPoint] {
        guard count > 0 else { return [] }
        return (0..<count).map { index in
            let angle = -CGFloat.pi / 2 + CGFloat(index) * 2 * .pi / CGFloat(count)
            let scale = scales?[index] ?? 1
            return CGPoint(x: center.x + cos(angle) * radius * scale, y: center.y + sin(angle) * radius * scale)
        }
    }
}

struct RadarGrid: Shape {
    let sides: Int
    let rings: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        guard sides > 2, rings > 0 else { return path }
        for ring in 1...rings {
            path.addLines(RadarGeometry.points(count: sides, radius: radius * CGFloat(ring) / CGFloat(rings), center: center))
            path.closeSubpath()
        }
        for point in RadarGeometry.points(count: sides, radius: radius, center: center) {
            path.move(to: center)
            path.addLine(to: point)
        }
        return path
    }
}

struct RadarPolygon: Shape {
    var scales: [CGFloat]
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2 * progress
        path.addLines(RadarGeometry.points(count: scales.count, radius: radius, center: center, scales: scales))
        path.closeSubpath()
        return path
    }
}
