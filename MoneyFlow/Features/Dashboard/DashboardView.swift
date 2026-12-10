//
//  DashboardView.swift
//  MoneyFlow
//

import SwiftUI

/// The Dashboard tab. Layout only: every figure comes from `DashboardViewModel`.
struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()

    var body: some View {
        let stats = viewModel.stats
        let breakdown = stats.categoryBreakdown

        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    DashboardHeader { viewModel.showingAddTransaction = true }

                    BalanceHeroCard(stats: stats)

                    InsightStrip(insights: stats.insights)

                    CashFlowTideCard(
                        period: $viewModel.flowPeriod,
                        buckets: stats.flowBuckets(for: viewModel.flowPeriod)
                    )

                    SpendingHeatmapCard(dailySpending: stats.dailySpending)

                    CategoryTreemapCard(slices: breakdown.slices, scope: breakdown.scope)

                    WeekdayRhythmCard(values: stats.weekdayRhythm)

                    RecentActivityCard(
                        recent: viewModel.recentTransactions,
                        allGroupedByDay: viewModel.transactionsGroupedByDay
                    )
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $viewModel.showingAddTransaction) {
                AddTransactionView()
            }
        }
    }
}

#Preview {
    DashboardView()
}
