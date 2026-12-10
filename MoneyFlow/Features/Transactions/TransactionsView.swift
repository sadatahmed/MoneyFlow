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
                    MonthSwitcher(
                        title: viewModel.monthTitle,
                        canGoBack: viewModel.canGoBack,
                        canGoForward: viewModel.canGoForward,
                        isSearching: viewModel.isSearching,
                        onBack: { withAnimation(.snappy) { viewModel.previousMonth() } },
                        onForward: { withAnimation(.snappy) { viewModel.nextMonth() } }
                    )
                    MonthSummaryCard(totals: viewModel.visibleTotals)
                    InlineSearchField(text: $viewModel.searchText, prompt: "Search notes, categories, accounts", prominentIcon: true)
                    filterChips
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))
                .listRowBackground(Color.clear)
            }

            if viewModel.groupedTransactions.isEmpty {
                Section {
                    PlaceholderView(
                        icon: viewModel.searchText.isEmpty ? "line.3.horizontal.decrease.circle" : "magnifyingglass",
                        message: viewModel.emptyMessage
                    )
                    .listRowBackground(Color.clear)
                }
            }

            TransactionDaySections(
                groups: viewModel.groupedTransactions,
                onSelect: { viewModel.selectedTransaction = $0 },
                onDelete: viewModel.delete
            )
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(.compact)
        .scrollDismissesKeyboard(.interactively)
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
        }
    }
}

