//
//  GoalDetailView.swift
//  MoneyFlow
//

import SwiftUI

/// One goal: how much is saved, the monthly plan, and every deposit and withdrawal.
struct GoalDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: GoalDetailViewModel

    init(goal: Goal) {
        _viewModel = StateObject(wrappedValue: GoalDetailViewModel(goal: goal))
    }

    var body: some View {
        Group {
            if let progress = viewModel.progress {
                content(progress)
            } else {
                Color.clear
            }
        }
        .background(Color.systemGroupedBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        viewModel.showingEdit = true
                    } label: {
                        Label("Edit Goal", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        viewModel.requestDelete()
                    } label: {
                        Label("Delete Goal", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("More")
            }
        }
        .sheet(isPresented: $viewModel.showingEdit) {
            GoalFormView(goal: viewModel.goal)
        }
        .sheet(item: $viewModel.moneySheet) { sheet in
            GoalMoneyView(goal: viewModel.goal, isTakingOut: sheet == .takeOut)
        }
        .alert(
            "Delete \(viewModel.goal.wrappedName)?",
            isPresented: Binding(get: { viewModel.deletePreview != nil }, set: { if !$0 { viewModel.deletePreview = nil } })
        ) {
            Button("Cancel", role: .cancel) { }
            Button("Delete Goal", role: .destructive) { viewModel.delete() }
        } message: {
            Text(viewModel.deleteMessage)
        }
        .alert(
            "Remove this entry?",
            isPresented: Binding(get: { viewModel.entryToDelete != nil }, set: { if !$0 { viewModel.entryToDelete = nil } })
        ) {
            Button("Cancel", role: .cancel) { }
            Button("Remove", role: .destructive) { viewModel.deleteEntry() }
        } message: {
            Text(viewModel.entryDeleteMessage)
        }
        .alert($viewModel.alert)
        // Deleted here, or on another phone (sync): nothing left to show, so go back.
        .onChange(of: viewModel.isDeleted || viewModel.isGone) { _, gone in
            if gone { dismiss() }
        }
        .onAppear {
            if viewModel.progress == nil { dismiss() }
        }
    }

    private func content(_ progress: GoalProgress) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                header(progress)
                savedCard(progress)
                HStack(spacing: 10) {
                    Button {
                        viewModel.moneySheet = .add
                    } label: {
                        Label("Add Money", systemImage: "plus")
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    Button {
                        viewModel.moneySheet = .takeOut
                    } label: {
                        Label("Take Out", systemImage: "minus")
                            .font(.headline)
                            .foregroundStyle(AppPalette.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                planCard(progress)
                historyCard
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
    }

    private func header(_ progress: GoalProgress) -> some View {
        VStack(spacing: 6) {
            IconBadge(systemName: GoalIcons.symbol(for: progress.goal.iconKey), size: 64, filled: true, largeGlyph: true)
                .padding(.bottom, 2)
            Text(progress.name)
                .font(.system(.title2, weight: .bold))
                .multilineTextAlignment(.center)
            Text("Target \(progress.target.formattedCurrency) by \(progress.targetLabel)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func savedCard(_ progress: GoalProgress) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Saved")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .textCase(.uppercase)
                Spacer()
                Text("\(Int((min(progress.fraction, 1) * 100).rounded()))%")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
            }
            Text(progress.saved.formattedCurrency)
                .font(.system(.largeTitle, weight: .bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            GoalProgressBar(fraction: progress.fraction, onDark: true)
                .frame(height: 10)
            Text(progress.isReached ? "Goal reached" : "\(progress.remaining.formattedCurrency) still to save")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.75))
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(AppPalette.heroGradient, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: AppPalette.heroShadow, radius: 18, y: 10)
    }

    private func planCard(_ progress: GoalProgress) -> some View {
        FormCard("Your plan") {
            if progress.isReached {
                FormRow(icon: "checkmark.circle.fill", title: "Goal reached") {
                    Text(progress.saved.formattedCurrency)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            } else if progress.isOverdue {
                FormRow(icon: "exclamationmark.circle.fill", title: "Target month passed") { planValue(progress.targetLabel) }
                FormDivider()
                FormRow(icon: "banknote.fill", title: "Still to save") { planValue(progress.remaining.formattedCurrency) }
            } else {
                FormRow(icon: "calendar.badge.clock", title: "Months left") {
                    planValue(progress.monthsLeft <= 0 ? "This month" : "\(progress.monthsLeft)")
                }
                FormDivider()
                FormRow(icon: "calendar", title: "Save each month") { planValue(progress.perMonth.formattedCurrency) }
                if let perYear = progress.perYear {
                    FormDivider()
                    FormRow(icon: "calendar", title: "Save each year") { planValue(perYear.formattedCurrency) }
                }
            }
        }
    }

    private func planValue(_ text: String) -> some View {
        Text(text)
            .fontWeight(.semibold)
            .monospacedDigit()
            .lineLimit(1)
    }

    private var historyCard: some View {
        let lines = viewModel.history
        return FormCard("History", footer: lines.isEmpty ? nil : "Long-press an entry to remove it.") {
            if lines.isEmpty {
                PlaceholderView(icon: GoalIcons.defaultSymbol, message: "Money you add or take out shows here.")
            }
            ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
                if index > 0 { FormDivider() }
                HStack(spacing: 12) {
                    IconBadge(systemName: line.isDeposit ? "plus" : "minus", size: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.title)
                            .fontWeight(.semibold)
                        Text(line.subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Text(line.amountText)
                        .font(.callout.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(line.isDeposit ? AppPalette.ink : .secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
                .onLongPressGesture {
                    viewModel.entryToDelete = line.entry
                }
                .accessibilityElement(children: .combine)
                .accessibilityAction(named: "Remove Entry") {
                    viewModel.entryToDelete = line.entry
                }
            }
        }
    }
}
