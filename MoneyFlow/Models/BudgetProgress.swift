//
//  BudgetProgress.swift
//  MoneyFlow
//

import CoreData

/// A budget measured against the spending in its current period.
///
/// Spending is worked out from the transactions themselves, so adding, editing or deleting a
/// transaction is reflected immediately and each budget resets when its period rolls over.
struct BudgetProgress: Identifiable {
    enum Status {
        case onTrack, aheadOfPace, nearLimit, overBudget

        var title: String {
            switch self {
            case .onTrack: return "On track"
            case .aheadOfPace: return "Spending fast"
            case .nearLimit: return "Near limit"
            case .overBudget: return "Over budget"
            }
        }
    }

    let budget: Budget
    let period: BudgetPeriod
    let spent: Double
    let interval: DateInterval
    /// Days left in the period, counting today.
    let daysLeft: Int
    let totalDays: Int

    var id: NSManagedObjectID { budget.objectID }
    var category: String { budget.category ?? "Uncategorized" }
    var limit: Double { budget.limit }
    var remaining: Double { limit - spent }
    var fraction: Double { limit > 0 ? spent / limit : 0 }
    var daysElapsed: Int { max(totalDays - daysLeft + 1, 1) }

    /// How far through the period today is, 0...1. Compared with `fraction` to show pace.
    var timeFraction: Double { totalDays > 0 ? Double(daysElapsed) / Double(totalDays) : 1 }

    var dailyAverage: Double { spent / Double(daysElapsed) }

    /// Spending by the end of the period if the current daily average continues.
    var projected: Double { dailyAverage * Double(totalDays) }

    /// What can be spent per remaining day and still finish within the limit.
    var safeDailySpend: Double { daysLeft > 0 ? max(remaining, 0) / Double(daysLeft) : 0 }

    var status: Status {
        if spent > limit { return .overBudget }
        if fraction >= 0.8 { return .nearLimit }
        if spent > 0 && projected > limit { return .aheadOfPace }
        return .onTrack
    }

    init(budget: Budget, transactions: [Transaction], now: Date = Date(), calendar: Calendar = .current) {
        self.budget = budget
        period = BudgetPeriod(stored: budget.period)
        let interval = period.interval(containing: now, calendar: calendar)
        self.interval = interval

        let category = budget.category ?? ""
        spent = transactions.reduce(0) { total, transaction in
            guard transaction.transactionType == .expense,
                  transaction.wrappedCategory.caseInsensitiveCompare(category) == .orderedSame,
                  interval.contains(transaction.wrappedDate) else { return total }
            return total + abs(transaction.amount)
        }

        let today = calendar.startOfDay(for: now)
        totalDays = max(calendar.dateComponents([.day], from: interval.start, to: interval.end).day ?? 1, 1)
        daysLeft = max(calendar.dateComponents([.day], from: today, to: interval.end).day ?? 0, 0)
    }
}
