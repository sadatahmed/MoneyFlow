//
//  GoalFormViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Form state for creating a goal or editing one.
@MainActor
final class GoalFormViewModel: ObservableObject {
    static let minMonths = 1
    static let maxMonths = 600
    /// Quick picks under the stepper.
    static let presets = [6, 12, 24, 36, 60]

    @Published var name = ""
    @Published var iconKey = GoalIcons.defaultKey
    @Published var target = ""
    @Published var alreadySaved = ""
    @Published private(set) var months = 12
    @Published var alert: AlertContent?

    /// Set when editing; `nil` when creating.
    let goal: Goal?
    private let repository: GoalRepository
    /// What's in the goal now, when editing (the plan is worked out from this).
    private let savedSoFar: Double

    init(goal: Goal? = nil, repository: GoalRepository = GoalRepository()) {
        self.goal = goal
        self.repository = repository
        if let goal {
            let progress = GoalProgress(goal: goal)
            name = goal.wrappedName
            iconKey = goal.iconKey ?? GoalIcons.defaultKey
            target = AmountInput.text(for: goal.target)
            months = min(max(progress.monthsLeft, Self.minMonths), Self.maxMonths)
            savedSoFar = progress.saved
        } else {
            savedSoFar = 0
        }
    }

    var isEditing: Bool { goal != nil }
    var title: String { isEditing ? "Edit Goal" : "New Goal" }
    var saveButtonTitle: String { isEditing ? "Save Changes" : "Create Goal" }

    private var targetValue: Double { AmountInput.parse(target) ?? 0 }
    private var startingAmount: Double { isEditing ? savedSoFar : AmountInput.parse(alreadySaved) ?? 0 }

    var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && targetValue > 0 }

    var monthsText: String { months == 1 ? "1 month" : "\(months) months" }
    var targetMonthText: String { "By \(GoalProgress.targetLabel(months: months))" }

    /// Shown in the dark box: how much a month (and a year, for goals a year or more away).
    var perMonth: Double { GoalProgress.perMonth(target: targetValue, alreadySaved: startingAmount, months: months) }
    var perYear: Double? { months >= 12 ? perMonth * 12 : nil }
    var alreadyCovered: Bool { targetValue > 0 && startingAmount >= targetValue }

    func changeMonths(by delta: Int) { months = min(max(months + delta, Self.minMonths), Self.maxMonths) }
    func pickMonths(_ value: Int) { months = min(max(value, Self.minMonths), Self.maxMonths) }

    static func presetLabel(_ months: Int) -> String {
        if months < 12 { return "\(months) months" }
        if months == 12 { return "1 year" }
        return "\(months / 12) years"
    }

    /// Returns `true` when saved and the sheet can close.
    func save() -> Bool {
        let date = GoalProgress.targetDate(months: months)
        do {
            if let goal {
                try repository.update(goal, name: name, iconKey: iconKey, target: targetValue, targetDate: date)
            } else {
                try repository.create(name: name, iconKey: iconKey, target: targetValue, targetDate: date, alreadySaved: max(0, startingAmount))
            }
            return true
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Save Goal")
            return false
        }
    }
}
