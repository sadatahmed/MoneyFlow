//
//  BudgetViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// State for the Budget tab: each budget measured against this period's spending.
@MainActor
final class BudgetViewModel: ObservableObject {
    @Published private(set) var budgets: [Budget] = []
    @Published private(set) var transactions: [Transaction] = []
    @Published var showingAddBudget = false
    /// The budget open in the edit sheet.
    @Published var editingBudget: Budget?
    @Published var alert: AlertContent?

    private let repository: BudgetRepository
    private let budgetsObserver: FetchedResultsObserver<Budget>
    private let transactionsObserver: FetchedResultsObserver<Transaction>

    init(
        repository: BudgetRepository = BudgetRepository(),
        transactionRepository: TransactionRepository = TransactionRepository()
    ) {
        self.repository = repository
        budgetsObserver = repository.observeBudgets()
        transactionsObserver = transactionRepository.observeTransactions()
        budgetsObserver.$objects.assign(to: &$budgets)
        transactionsObserver.$objects.assign(to: &$transactions)
    }

    var isEmpty: Bool { budgets.isEmpty }

    /// Budgets that need attention first, then by category.
    var progress: [BudgetProgress] {
        budgets
            .map { BudgetProgress(budget: $0, transactions: transactions) }
            .sorted {
                if $0.status.rank != $1.status.rank { return $0.status.rank > $1.status.rank }
                return $0.category < $1.category
            }
    }

    var summary: BudgetSummary { BudgetSummary(progress: progress) }

    func delete(_ budget: Budget) {
        do {
            try repository.delete(budget)
        } catch {
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Delete Budget")
        }
    }
}

private extension BudgetProgress.Status {
    var rank: Int {
        switch self {
        case .overBudget: return 2
        case .nearLimit: return 1
        case .aheadOfPace: return 1
        case .onTrack: return 0
        }
    }
}

/// Combined figures across every budget's current period.
struct BudgetSummary {
    let totalLimit: Double
    let totalSpent: Double
    let budgetCount: Int
    let overBudgetCount: Int
    let nearLimitCount: Int
    let aheadOfPaceCount: Int

    init(progress: [BudgetProgress]) {
        totalLimit = progress.reduce(0) { $0 + $1.limit }
        totalSpent = progress.reduce(0) { $0 + $1.spent }
        budgetCount = progress.count
        overBudgetCount = progress.filter { $0.status == .overBudget }.count
        nearLimitCount = progress.filter { $0.status == .nearLimit }.count
        aheadOfPaceCount = progress.filter { $0.status == .aheadOfPace }.count
    }

    var remaining: Double { totalLimit - totalSpent }

    /// Spent ÷ limit, or 0 when there is no limit yet.
    var usedFraction: Double { totalLimit > 0 ? totalSpent / totalLimit : 0 }

    var needsAttention: Bool { overBudgetCount + nearLimitCount + aheadOfPaceCount > 0 }

    var headline: String {
        if overBudgetCount > 0 {
            return overBudgetCount == 1 ? "1 budget is over its limit" : "\(overBudgetCount) budgets are over their limit"
        }
        if nearLimitCount > 0 {
            return nearLimitCount == 1 ? "1 budget is close to its limit" : "\(nearLimitCount) budgets are close to their limit"
        }
        if aheadOfPaceCount > 0 {
            return aheadOfPaceCount == 1 ? "1 budget is spending faster than planned" : "\(aheadOfPaceCount) budgets are spending faster than planned"
        }
        return "Everything is on track"
    }
}
