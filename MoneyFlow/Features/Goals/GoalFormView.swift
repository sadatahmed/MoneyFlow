//
//  GoalFormView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet for creating or editing a savings goal. Form state lives in `GoalFormViewModel`.
struct GoalFormView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: GoalFormViewModel

    init(goal: Goal? = nil) {
        _viewModel = StateObject(wrappedValue: GoalFormViewModel(goal: goal))
    }

    private let iconColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 4) {
                        IconBadge(systemName: GoalIcons.symbol(for: viewModel.iconKey), size: 64, filled: true)
                            .padding(.bottom, 8)
                        Text("Target amount")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                        AmountField(text: $viewModel.target, autoFocus: !viewModel.isEditing)
                    }

                    FormCard(footer: viewModel.isEditing ? nil : "Money you've already put aside for this. It doesn't change any account.") {
                        FormRow(icon: "textformat", title: "Name") {
                            TextField("Japan trip", text: $viewModel.name)
                                .multilineTextAlignment(.trailing)
                                .textInputAutocapitalization(.words)
                        }
                        if !viewModel.isEditing {
                            FormDivider()
                            FormRow(icon: "banknote", title: "Already saved") {
                                TextField("0", text: $viewModel.alreadySaved)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .onChange(of: viewModel.alreadySaved) { _, newValue in
                                        let cleaned = AmountInput.sanitized(newValue)
                                        if cleaned != newValue { viewModel.alreadySaved = cleaned }
                                    }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Icon")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                            .padding(.leading, 4)
                        LazyVGrid(columns: iconColumns, spacing: 8) {
                            ForEach(GoalIcons.options) { option in
                                iconCell(option)
                            }
                        }
                        .padding(12)
                        .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    FormCard("When do you want it?") {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(viewModel.monthsText)
                                    .font(.headline)
                                Text(viewModel.targetMonthText)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            HStack(spacing: 8) {
                                stepButton("minus", label: "One month sooner") { viewModel.changeMonths(by: -1) }
                                stepButton("plus", label: "One month later") { viewModel.changeMonths(by: 1) }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(GoalFormViewModel.presets, id: \.self) { months in
                                    ChoiceChip(
                                        title: GoalFormViewModel.presetLabel(months),
                                        isSelected: viewModel.months == months
                                    ) { viewModel.pickMonths(months) }
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                        .padding(.bottom, 14)
                    }

                    planBox
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle(viewModel.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .primaryAction(viewModel.saveButtonTitle, isEnabled: viewModel.canSave) {
                if viewModel.save() { dismiss() }
            }
            .alert($viewModel.alert)
        }
    }

    /// The dark box under the form: how much to put aside to reach the goal on time.
    private var planBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("To reach it on time")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.6))
                .textCase(.uppercase)
            if viewModel.alreadyCovered {
                Text("You've already saved enough.")
                    .font(.headline)
            } else {
                planLine("Each month", amount: viewModel.perMonth)
                if let perYear = viewModel.perYear {
                    planLine("Each year", amount: perYear)
                }
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(AppPalette.heroGradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func planLine(_ title: String, amount: Double) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
            Spacer()
            Text(amount.formattedCurrency)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private func iconCell(_ option: CategoryIconOption) -> some View {
        let isSelected = option.key == viewModel.iconKey
        return Button {
            viewModel.iconKey = option.key
        } label: {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? AppPalette.ink : AppPalette.muted)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Image(systemName: option.symbol)
                        .font(.system(size: 18))
                        .foregroundStyle(isSelected ? AppPalette.inverseInk : AppPalette.ink)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func stepButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 36, height: 36)
                .background(Circle().fill(AppPalette.muted))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

#Preview {
    GoalFormView()
}
