//
//  BudgetView.swift
//  MoneyFlow
//

import SwiftUI

/// The two sides of the Budgets tab.
enum BudgetSection: String, CaseIterable, Identifiable {
    case budgets = "Budget"
    case goals = "Goals"
    var id: String { rawValue }
}

/// The Budget tab: overall progress and one card per budget. A switcher under the title flips
/// to Goals (things the user is saving up for); everything else on the budget side is unchanged.
struct BudgetView: View {
    @StateObject private var viewModel = BudgetViewModel()
    @StateObject private var goalsViewModel = GoalsViewModel()
    @State private var budgetToDelete: Budget?
    @State private var section: BudgetSection = .budgets

    private var showsGoals: Bool { section == .goals }

    var body: some View {
        NavigationStack {
            Group {
                if showsGoals ? goalsViewModel.isEmpty : viewModel.isEmpty {
                    VStack(spacing: 0) {
                        switcher
                            .padding(.horizontal, 16)
                            .padding(.top, 8)
                        if showsGoals {
                            EmptyStateView(
                                title: "No Goals Yet",
                                message: "Saving for a trip, a laptop or a home? Set a goal and MoneyFlow tells you how much to put aside each month.",
                                systemImage: GoalIcons.defaultSymbol,
                                actionTitle: "Create Goal",
                                action: { goalsViewModel.showingAddGoal = true }
                            )
                            .frame(maxHeight: .infinity)
                        } else {
                            EmptyStateView(
                                title: "No Budgets Yet",
                                message: "Set a spending limit for a category. MoneyFlow tracks it from your transactions and starts fresh every period.",
                                systemImage: "chart.pie",
                                actionTitle: "Create Budget",
                                action: { viewModel.showingAddBudget = true }
                            )
                            .frame(maxHeight: .infinity)
                        }
                    }
                } else if showsGoals {
                    goalsContent
                } else {
                    content
                }
            }
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle("Budgets")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if showsGoals { goalsViewModel.showingAddGoal = true } else { viewModel.showingAddBudget = true }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                    .accessibilityLabel(showsGoals ? "Add goal" : "Add budget")
                }
            }
            .sheet(isPresented: $viewModel.showingAddBudget) {
                AddBudgetView()
            }
            .sheet(item: $viewModel.editingBudget) { budget in
                AddBudgetView(budget: budget)
            }
            .sheet(isPresented: $goalsViewModel.showingAddGoal) {
                GoalFormView()
            }
            .navigationDestination(for: Goal.self) { goal in
                GoalDetailView(goal: goal)
            }
            .alert(
                "Delete the \(budgetToDelete?.category ?? "") budget?",
                isPresented: Binding(get: { budgetToDelete != nil }, set: { if !$0 { budgetToDelete = nil } })
            ) {
                Button("Cancel", role: .cancel) { }
                Button("Delete Budget", role: .destructive) {
                    if let budgetToDelete { viewModel.delete(budgetToDelete) }
                }
            } message: {
                Text("Your transactions are not affected.")
            }
            .alert($viewModel.alert)
        }
    }

    private var switcher: some View {
        Picker("Section", selection: $section) {
            ForEach(BudgetSection.allCases) { section in
                Text(section.rawValue).tag(section)
            }
        }
        .pickerStyle(.segmented)
    }

    private var goalsContent: some View {
        ScrollView {
            VStack(spacing: 16) {
                switcher
                GoalsOverviewCard(summary: goalsViewModel.summary)

                ForEach(goalsViewModel.progress) { progress in
                    NavigationLink(value: progress.goal) {
                        GoalCard(progress: progress)
                    }
                    .buttonStyle(PressableButtonStyle())
                }

                Text("Tap a goal to add money or see its plan.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .animation(.snappy, value: goalsViewModel.goals.count)
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 16) {
                switcher
                BudgetOverviewCard(summary: viewModel.summary)

                ForEach(viewModel.progress) { progress in
                    Button {
                        viewModel.editingBudget = progress.budget
                    } label: {
                        BudgetCard(progress: progress)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .contextMenu {
                        Button {
                            viewModel.editingBudget = progress.budget
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            budgetToDelete = progress.budget
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }

                Text("Tap a budget to change its limit or period.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .animation(.snappy, value: viewModel.budgets.count)
        }
    }
}

#Preview {
    BudgetView()
}
