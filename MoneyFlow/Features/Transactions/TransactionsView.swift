//
//  TransactionsView.swift
//  MoneyFlow
//

import SwiftUI

/// The Transactions tab: a searchable, filterable list grouped by day.
struct TransactionsView: View {
    @StateObject private var viewModel = TransactionsViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isEmpty {
                    EmptyStateView(
                        title: "No Transactions Yet",
                        message: "Record your income and spending to see where your money goes.",
                        systemImage: "list.bullet.rectangle",
                        actionTitle: "Add Transaction",
                        action: { viewModel.showingAddTransaction = true }
                    )
                    .frame(maxHeight: .infinity)
                    .background(Color.systemGroupedBackground)
                } else {
                    list
                }
            }
            .navigationTitle("Transactions")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.showingAddTransaction = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                    .accessibilityLabel("Add transaction")
                }
            }
            .sheet(isPresented: $viewModel.showingAddTransaction) {
                AddTransactionView()
            }
            .sheet(item: $viewModel.selectedTransaction) { transaction in
                TransactionDetailSheet(transaction: transaction)
            }
            .alert($viewModel.alert)
        }
    }

    private var list: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    filterChips
                    totalsStrip
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))
                .listRowBackground(Color.clear)
            }

            TransactionDaySections(
                groups: viewModel.groupedTransactions,
                onSelect: { viewModel.selectedTransaction = $0 },
                onDelete: viewModel.delete
            )
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(.compact)
        .searchable(text: $viewModel.searchText, prompt: "Category, note or account")
        .overlay {
            if viewModel.groupedTransactions.isEmpty {
                if viewModel.searchText.isEmpty {
                    ContentUnavailableView("No \(viewModel.selectedFilter.title) Transactions",
                                           systemImage: "line.3.horizontal.decrease.circle")
                } else {
                    ContentUnavailableView.search(text: viewModel.searchText)
                }
            }
        }
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TransactionFilter.allCases, id: \.self) { filter in
                    ChoiceChip(title: filter.title, isSelected: viewModel.selectedFilter == filter) {
                        viewModel.selectedFilter = filter
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var totalsStrip: some View {
        let totals = viewModel.visibleTotals
        return HStack(spacing: 10) {
            TotalTile(title: "Money in", value: totals.income, icon: "arrow.down.left")
            TotalTile(title: "Money out", value: totals.expense, icon: "arrow.up.right")
        }
        .padding(.horizontal, 20)
    }
}

/// Small total used above transaction lists.
struct TotalTile: View {
    let title: String
    let value: Double
    let icon: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 40, height: 40)
                .background(Circle().fill(AppPalette.muted))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value.formattedCurrency)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
