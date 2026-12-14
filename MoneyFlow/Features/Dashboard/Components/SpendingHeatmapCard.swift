//
//  SpendingHeatmapCard.swift
//  MoneyFlow
//

import SwiftUI

struct SpendingHeatmapCard: View {
    let dailySpending: [Date: Double]
    @State private var selectedDay: Date?

    private let weekCount = 17
    private let gap: CGFloat = 3
    private let calendar = Calendar.current

    private var today: Date { calendar.startOfDay(for: .now) }

    private var columns: [[Date]] {
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start,
              let first = calendar.date(byAdding: .weekOfYear, value: -(weekCount - 1), to: weekStart) else { return [] }
        return (0..<weekCount).map { column in
            (0..<7).compactMap { row in calendar.date(byAdding: .day, value: column * 7 + row, to: first) }
        }
    }

    private var maxSpend: Double {
        let start = columns.first?.first ?? today
        return dailySpending.filter { $0.key >= start }.values.max() ?? 0
    }

    private var noSpendStreak: Int {
        var streak = 0
        var day = today
        while (dailySpending[day] ?? 0) == 0, streak < 365 {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    private var weekdayLetters: [String] {
        (0..<7).map { index in
            let weekday = (calendar.firstWeekday - 1 + index) % 7
            return calendar.veryShortWeekdaySymbols[weekday]
        }
    }

    private var caption: String {
        guard let selectedDay else { return "Daily spending · last \(weekCount) weeks" }
        let amount = dailySpending[selectedDay] ?? 0
        let date = selectedDay.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        return amount > 0 ? "\(date) · \(amount.formattedCurrency)" : "\(date) · No spending"
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader("Spending heatmap", subtitle: caption)

                VStack(spacing: gap) {
                    monthLabels
                    grid
                }

                HStack(spacing: 0) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(AppPalette.ink)
                    Spacer().frame(width: 5)
                    Text("\(noSpendStreak)-day no-spend streak")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.ink)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 3) {
                        Text("Less")
                        ForEach(0..<5) { level in
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(color(forLevel: level))
                                .frame(width: 10, height: 10)
                        }
                        Text("More")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var monthLabels: some View {
        let cols = columns
        return HStack(spacing: gap) {
            Color.clear.frame(height: 12)
            ForEach(cols.indices, id: \.self) { index in
                Color.clear
                    .frame(height: 12)
                    .overlay(alignment: .leading) {
                        if let label = monthLabel(for: index, in: cols) {
                            Text(label)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                    }
            }
        }
    }

    private func monthLabel(for index: Int, in cols: [[Date]]) -> String? {
        guard let start = cols[index].first else { return nil }
        if index == 0 { return start.formatted(.dateTime.month(.abbreviated)) }
        guard let previous = cols[index - 1].first else { return nil }
        let changed = calendar.component(.month, from: start) != calendar.component(.month, from: previous)
        return changed ? start.formatted(.dateTime.month(.abbreviated)) : nil
    }

    private var grid: some View {
        let cols = columns
        let peak = maxSpend
        return HStack(alignment: .top, spacing: gap) {
            VStack(spacing: gap) {
                ForEach(0..<7, id: \.self) { row in
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .overlay {
                            Text(row % 2 == 1 ? weekdayLetters[row] : "")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                }
            }
            ForEach(cols.indices, id: \.self) { column in
                VStack(spacing: gap) {
                    ForEach(cols[column], id: \.self) { day in
                        cell(for: day, peak: peak)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cell(for day: Date, peak: Double) -> some View {
        let isFuture = day > today
        let amount = dailySpending[day] ?? 0
        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
            .fill(isFuture ? Color.clear : color(forLevel: level(for: amount, peak: peak)))
            .overlay {
                if selectedDay == day || (selectedDay == nil && day == today) {
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .stroke(Color.primary.opacity(selectedDay == day ? 0.9 : 0.35), lineWidth: 1.2)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .contentShape(Rectangle())
            .onTapGesture {
                guard !isFuture else { return }
                withAnimation(.snappy) { selectedDay = selectedDay == day ? nil : day }
            }
    }

    private func level(for amount: Double, peak: Double) -> Int {
        guard amount > 0, peak > 0 else { return 0 }
        let ratio = amount / peak
        switch ratio {
        case ..<0.25: return 1
        case ..<0.5: return 2
        case ..<0.75: return 3
        default: return 4
        }
    }

    private func color(forLevel level: Int) -> Color {
        switch level {
        case 0: return AppPalette.muted
        case 1: return AppPalette.ink.opacity(0.22)
        case 2: return AppPalette.ink.opacity(0.42)
        case 3: return AppPalette.ink.opacity(0.66)
        default: return AppPalette.ink.opacity(0.92)
        }
    }
}
