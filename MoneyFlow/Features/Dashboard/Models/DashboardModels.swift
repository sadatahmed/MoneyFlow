//
//  DashboardModels.swift
//  MoneyFlow
//

import SwiftUI

struct BalancePoint: Identifiable {
    var id: Date { date }
    let date: Date
    let balance: Double
}

struct FlowBucket: Identifiable {
    var id: Date { date }
    let date: Date
    let income: Double
    let expense: Double
    let cumulativeNet: Double
}

struct CategorySlice: Identifiable {
    var id: String { name }
    let name: String
    let amount: Double
    let share: Double
}

struct WeekdayValue: Identifiable {
    var id: Int { weekday }
    let weekday: Int
    let short: String
    let full: String
    let average: Double
}

struct Insight: Identifiable {
    var id: String { title }
    let title: String
    let value: String
    let detail: String
    let icon: String
    let tint: Color
}

enum FlowPeriod: String, CaseIterable, Identifiable {
    case week = "Week"
    case month = "Month"
    case year = "Year"

    var id: String { rawValue }

    var unit: Calendar.Component {
        switch self {
        case .week, .month: return .day
        case .year: return .month
        }
    }

    var bucketCount: Int {
        switch self {
        case .week: return 7
        case .month: return 30
        case .year: return 12
        }
    }

    var axisFormat: Date.FormatStyle {
        switch self {
        case .week: return .dateTime.weekday(.abbreviated)
        case .month: return .dateTime.day()
        case .year: return .dateTime.month(.narrow)
        }
    }

    var axisLabelCount: Int {
        switch self {
        case .week: return 7
        case .month: return 6
        case .year: return 12
        }
    }

    var selectionFormat: Date.FormatStyle {
        switch self {
        case .week, .month: return .dateTime.weekday(.abbreviated).day().month(.abbreviated)
        case .year: return .dateTime.month(.wide).year()
        }
    }

    var summaryLabel: String {
        switch self {
        case .week: return "Last 7 days"
        case .month: return "Last 30 days"
        case .year: return "Last 12 months"
        }
    }
}
