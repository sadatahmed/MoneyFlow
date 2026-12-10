//
//  GoalProgress.swift
//  MoneyFlow
//

import CoreData

/// Non-optional accessors for the Core Data `Goal` and `GoalEntry` entities.
extension Goal {
    var wrappedName: String { name ?? "Goal" }
    var wrappedTargetDate: Date { targetDate ?? Date() }
    var entryList: [GoalEntry] { (entries?.allObjects as? [GoalEntry]) ?? [] }
}

extension GoalEntry {
    var wrappedDate: Date { date ?? Date() }
    var wrappedNote: String { note ?? "" }
}

/// A savings goal measured against today: how much is saved, and how much to put aside each
/// month (and year) to reach the target by the chosen month.
///
/// The monthly amount is what's still missing spread over the months left, so it adjusts by
/// itself: skip a month and the remaining months ask for a little more.
struct GoalProgress: Identifiable {
    let goal: Goal
    /// Newest first.
    let entries: [GoalEntry]
    let saved: Double
    let monthsLeft: Int

    init(goal: Goal, today: Date = Date(), calendar: Calendar = .current) {
        self.goal = goal
        entries = goal.entryList.sorted { $0.wrappedDate > $1.wrappedDate }
        saved = max(0, entries.reduce(0) { $0 + $1.amount })
        monthsLeft = Self.months(from: today, to: goal.wrappedTargetDate, calendar: calendar)
    }

    var id: NSManagedObjectID { goal.objectID }
    var name: String { goal.wrappedName }
    var target: Double { goal.target }
    var remaining: Double { max(0, target - saved) }
    var fraction: Double { target > 0 ? saved / target : 0 }
    var isReached: Bool { target > 0 && saved >= target }
    var isOverdue: Bool { !isReached && monthsLeft < 0 }

    /// What to put aside each month, rounded up to a whole amount. In the last month (or later) it's everything left.
    var perMonth: Double { isReached ? 0 : (remaining / Double(max(monthsLeft, 1))).rounded(.up) }

    /// Only for goals a year or more away: for closer ones it would just repeat what's left.
    var perYear: Double? { !isReached && monthsLeft >= 12 ? perMonth * 12 : nil }

    var targetLabel: String { goal.wrappedTargetDate.formatted(.dateTime.month(.abbreviated).year()) }

    var timeLeftText: String {
        if isReached { return "Reached" }
        switch monthsLeft {
        case ..<0: return "Was due \(targetLabel)"
        case 0: return "Due this month"
        case 1: return "1 month left"
        default: return "\(monthsLeft) months left"
        }
    }

    /// "By Dec 2027 · 12 months left"
    var scheduleText: String { isOverdue ? timeLeftText : "By \(targetLabel) · \(timeLeftText)" }

    // MARK: - Helpers for the form

    /// Months from this month to `date`'s month: Dec 2026 → Dec 2027 is 12. Negative once past.
    static func months(from start: Date, to date: Date, calendar: Calendar = .current) -> Int {
        let from = calendar.dateComponents([.year, .month], from: start)
        let to = calendar.dateComponents([.year, .month], from: date)
        return ((to.year ?? 0) - (from.year ?? 0)) * 12 + ((to.month ?? 0) - (from.month ?? 0))
    }

    /// Stored target date for "in `months` months": the last day of that month.
    static func targetDate(months: Int, from today: Date = Date(), calendar: Calendar = .current) -> Date {
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
        let monthStart = calendar.date(byAdding: .month, value: months, to: startOfMonth) ?? today
        return calendar.date(byAdding: DateComponents(month: 1, day: -1), to: monthStart) ?? monthStart
    }

    /// "Dec 2027" for a goal `months` months from now.
    static func targetLabel(months: Int, from today: Date = Date()) -> String {
        targetDate(months: months, from: today).formatted(.dateTime.month(.abbreviated).year())
    }

    /// Monthly amount for a goal before it's saved (same rounding as `perMonth`).
    static func perMonth(target: Double, alreadySaved: Double, months: Int) -> Double {
        (max(0, target - alreadySaved) / Double(max(months, 1))).rounded(.up)
    }
}

/// Totals across every goal, for the card at the top of the Goals list.
struct GoalsSummary {
    let count: Int
    let totalSaved: Double
    let totalTarget: Double
    let monthlyNeeded: Double
    let allReached: Bool

    init(goals: [GoalProgress]) {
        count = goals.count
        totalSaved = goals.reduce(0) { $0 + $1.saved }
        totalTarget = goals.reduce(0) { $0 + $1.target }
        monthlyNeeded = goals.reduce(0) { $0 + $1.perMonth }
        allReached = !goals.isEmpty && goals.allSatisfy(\.isReached)
    }

    var fraction: Double { totalTarget > 0 ? totalSaved / totalTarget : 0 }
    var countText: String { count == 1 ? "1 goal" : "\(count) goals" }
}

/// What deleting a goal does to account balances, shown before the user confirms.
struct GoalDeletePreview {
    /// Account name and the amount that goes back to it (negative if more was taken out to it than put in).
    let refunds: [(name: String, amount: Double)]
    /// Money saved without an account: it simply disappears with the goal.
    let removed: Double
}
