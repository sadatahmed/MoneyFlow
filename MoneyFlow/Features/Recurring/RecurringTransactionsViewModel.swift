//
//  RecurringTransactionsViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// State for the list of repeating transactions in Settings.
@MainActor
final class RecurringTransactionsViewModel: ObservableObject {
    @Published private(set) var schedules: [RecurringTransaction] = []
    @Published var alert: AlertContent?

    private let repository: TransactionRepository
    private let observer: FetchedResultsObserver<RecurringTransaction>

    init(repository: TransactionRepository = TransactionRepository()) {
        self.repository = repository
        observer = repository.observeRecurringSchedules()
        observer.$objects.assign(to: &$schedules)
    }

    /// Active schedules first (soonest next date), finished ones last.
    var sortedSchedules: [RecurringTransaction] {
        schedules.sorted {
            switch ($0.nextOccurrence(), $1.nextOccurrence()) {
            case let (a?, b?): return a < b
            case (_?, nil): return true
            default: return false
            }
        }
    }

    /// Expected net amount per month across active schedules (income minus spending).
    var monthlyNet: Double {
        schedules.reduce(0) { total, schedule in
            guard schedule.nextOccurrence() != nil, let amount = schedule.transaction?.amount else { return total }
            let perMonth: Double
            switch schedule.wrappedFrequency {
            case .daily: perMonth = 30.4
            case .weekly: perMonth = 4.35
            case .monthly: perMonth = 1
            case .yearly: perMonth = 1.0 / 12
            }
            return total + amount * perMonth
        }
    }

    func stop(_ schedule: RecurringTransaction) {
        do {
            try repository.stopRepeating(schedule)
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Stop")
        }
    }
}
