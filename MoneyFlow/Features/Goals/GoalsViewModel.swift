//
//  GoalsViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// State for the Goals side of the Budgets tab.
@MainActor
final class GoalsViewModel: ObservableObject {
    @Published private(set) var goals: [Goal] = []
    /// Watched only so the list refreshes when money moves in or out of a goal.
    @Published private(set) var entries: [GoalEntry] = []
    @Published var showingAddGoal = false

    private let goalsObserver: FetchedResultsObserver<Goal>
    private let entriesObserver: FetchedResultsObserver<GoalEntry>

    init(repository: GoalRepository = GoalRepository()) {
        goalsObserver = repository.observeGoals()
        entriesObserver = repository.observeEntries()
        goalsObserver.$objects.assign(to: &$goals)
        entriesObserver.$objects.assign(to: &$entries)
    }

    var isEmpty: Bool { goals.isEmpty }

    /// Goals still being saved for, soonest first; reached ones last.
    var progress: [GoalProgress] {
        _ = entries.count
        return goals
            .map { GoalProgress(goal: $0) }
            .sorted {
                if $0.isReached != $1.isReached { return !$0.isReached }
                if $0.goal.wrappedTargetDate != $1.goal.wrappedTargetDate { return $0.goal.wrappedTargetDate < $1.goal.wrappedTargetDate }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
    }

    var summary: GoalsSummary { GoalsSummary(goals: progress) }
}
