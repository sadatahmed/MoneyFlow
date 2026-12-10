//
//  BudgetPeriod.swift
//  MoneyFlow
//

import Foundation

/// How long a budget's limit covers. Stored in `Budget.period`.
/// Spending is counted from the start of the current week, month or year, so every budget
/// starts fresh when its period rolls over.
enum BudgetPeriod: String, CaseIterable, Identifiable {
    case weekly
    case monthly
    case yearly

    init(stored value: String?) {
        self = BudgetPeriod(rawValue: value ?? "") ?? .monthly
    }

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    /// "week", "month", "year".
    var unit: String {
        switch self {
        case .weekly: return "week"
        case .monthly: return "month"
        case .yearly: return "year"
        }
    }

    private var calendarComponent: Calendar.Component {
        switch self {
        case .weekly: return .weekOfYear
        case .monthly: return .month
        case .yearly: return .year
        }
    }

    /// The current period that contains `date`, e.g. 1 Dec – 1 Jan for a monthly budget.
    func interval(containing date: Date, calendar: Calendar = .current) -> DateInterval {
        calendar.dateInterval(of: calendarComponent, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
    }
}
