//
//  DashboardStats.swift
//  MoneyFlow
//

import SwiftUI

/// Snapshot of everything the dashboard shows, computed once per render.
/// Transfers between the user's own accounts are excluded from income/expense figures.
struct DashboardStats {
    struct Entry {
        let date: Date
        let amount: Double
        let category: String
        let isTransfer: Bool
    }

    let entries: [Entry]
    let totalBalance: Double
    let accountCount: Int
    private let calendar = Calendar.current
    private let now = Date()

    init(transactions: [Transaction], accounts: [Account]) {
        entries = transactions.map {
            Entry(date: $0.wrappedDate, amount: $0.amount, category: $0.wrappedCategory, isTransfer: $0.isTransferEntry)
        }
        totalBalance = accounts.reduce(0) { $0 + $1.balance }
        accountCount = accounts.count
    }

    private var cashEntries: [Entry] { entries.filter { !$0.isTransfer } }
    private var expenses: [Entry] { cashEntries.filter { $0.amount < 0 } }

    private func isInMonth(_ entry: Entry, offset: Int = 0) -> Bool {
        guard let reference = calendar.date(byAdding: .month, value: offset, to: now) else { return false }
        return calendar.isDate(entry.date, equalTo: reference, toGranularity: .month)
    }

    // MARK: Month totals
    var monthIncome: Double {
        cashEntries.filter { $0.amount > 0 && isInMonth($0) }.reduce(0) { $0 + $1.amount }
    }

    var monthExpense: Double {
        expenses.filter { isInMonth($0) }.reduce(0) { $0 - $1.amount }
    }

    var lastMonthExpense: Double {
        expenses.filter { isInMonth($0, offset: -1) }.reduce(0) { $0 - $1.amount }
    }

    var monthNet: Double { monthIncome - monthExpense }

    // MARK: Balance over the last 30 days
    var balanceSeries: [BalancePoint] {
        let today = calendar.startOfDay(for: now)
        return (0..<30).reversed().compactMap { offset -> BalancePoint? in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
            let after = entries.filter { $0.date >= end }.reduce(0) { $0 + $1.amount }
            return BalancePoint(date: day, balance: totalBalance - after)
        }
    }

    // MARK: Cash flow buckets
    func flowBuckets(for period: FlowPeriod) -> [FlowBucket] {
        guard let currentStart = calendar.dateInterval(of: period.unit, for: now)?.start else { return [] }
        var runningNet = 0.0
        return (0..<period.bucketCount).reversed().compactMap { offset -> FlowBucket? in
            guard let start = calendar.date(byAdding: period.unit, value: -offset, to: currentStart),
                  let end = calendar.date(byAdding: period.unit, value: 1, to: start) else { return nil }
            let slice = cashEntries.filter { $0.date >= start && $0.date < end }
            let income = slice.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount }
            let expense = slice.filter { $0.amount < 0 }.reduce(0) { $0 - $1.amount }
            runningNet += income - expense
            return FlowBucket(date: start, income: income, expense: expense, cumulativeNet: runningNet)
        }
    }

    // MARK: Daily spending (heatmap)
    var dailySpending: [Date: Double] {
        var result: [Date: Double] = [:]
        for entry in expenses {
            result[calendar.startOfDay(for: entry.date), default: 0] -= entry.amount
        }
        return result
    }

    // MARK: Category breakdown (treemap)
    var categoryBreakdown: (slices: [CategorySlice], scope: String) {
        let thisMonth = expenses.filter { isInMonth($0) }
        if !thisMonth.isEmpty {
            return (Self.slices(from: thisMonth), "This month")
        }
        let cutoff = calendar.date(byAdding: .day, value: -90, to: now) ?? now
        return (Self.slices(from: expenses.filter { $0.date >= cutoff }), "Last 90 days")
    }

    private static func slices(from list: [Entry]) -> [CategorySlice] {
        let total = list.reduce(0) { $0 - $1.amount }
        guard total > 0 else { return [] }
        let sorted = Dictionary(grouping: list, by: \.category)
            .map { name, items in (name: name, amount: items.reduce(0) { $0 - $1.amount }) }
            .sorted { $0.amount > $1.amount }

        // Keep the treemap readable: fold the long tail into one tile.
        let maxTiles = 7
        var tiles = sorted.prefix(maxTiles - 1).map { CategorySlice(name: $0.name, amount: $0.amount, share: $0.amount / total) }
        if sorted.count > maxTiles - 1 {
            let rest = sorted.dropFirst(maxTiles - 1).reduce(0) { $0 + $1.amount }
            tiles.append(CategorySlice(name: "More", amount: rest, share: rest / total))
        }
        return tiles
    }

    // MARK: Weekday rhythm (radar)
    var weekdayRhythm: [WeekdayValue] {
        let weeks = 12
        let cutoff = calendar.date(byAdding: .weekOfYear, value: -weeks, to: now) ?? now
        var totals: [Int: Double] = [:]
        for entry in expenses where entry.date >= cutoff {
            totals[calendar.component(.weekday, from: entry.date), default: 0] -= entry.amount
        }
        return (0..<7).map { index in
            let weekday = (calendar.firstWeekday - 1 + index) % 7 + 1
            return WeekdayValue(
                weekday: weekday,
                short: calendar.shortWeekdaySymbols[weekday - 1],
                full: calendar.standaloneWeekdaySymbols[weekday - 1],
                average: (totals[weekday] ?? 0) / Double(weeks)
            )
        }
    }

    // MARK: Insights
    var insights: [Insight] {
        let monthName = now.formatted(.dateTime.month(.wide))
        let dayOfMonth = Double(max(calendar.component(.day, from: now), 1))
        var items: [Insight] = []

        items.append(Insight(
            title: "Daily average",
            value: (monthExpense / dayOfMonth).formattedCurrency,
            detail: "per day in \(monthName)",
            icon: "calendar",
            tint: AppPalette.ink
        ))

        if monthIncome > 0 {
            let rate = monthNet / monthIncome
            items.append(Insight(
                title: "Savings rate",
                value: rate.formatted(.percent.precision(.fractionLength(0))),
                detail: rate >= 0 ? "of income kept" : "spent beyond income",
                icon: "leaf.fill",
                tint: AppPalette.ink
            ))
        } else {
            items.append(Insight(
                title: "Savings rate",
                value: "—",
                detail: "no income this month",
                icon: "leaf.fill",
                tint: AppPalette.ink
            ))
        }

        if lastMonthExpense > 0 {
            let change = (monthExpense - lastMonthExpense) / lastMonthExpense
            items.append(Insight(
                title: "vs last month",
                value: (change >= 0 ? "↑ " : "↓ ") + abs(change).formatted(.percent.precision(.fractionLength(0))),
                detail: change >= 0 ? "more spending" : "less spending",
                icon: "arrow.left.arrow.right",
                tint: AppPalette.ink
            ))
        } else {
            items.append(Insight(
                title: "vs last month",
                value: "New",
                detail: "no spending last month",
                icon: "arrow.left.arrow.right",
                tint: AppPalette.ink
            ))
        }

        if let biggest = expenses.filter({ isInMonth($0) }).min(by: { $0.amount < $1.amount }) {
            items.append(Insight(
                title: "Biggest spend",
                value: abs(biggest.amount).formattedCurrency,
                detail: biggest.category,
                icon: "flame.fill",
                tint: AppPalette.ink
            ))
        }
        return items
    }
}
