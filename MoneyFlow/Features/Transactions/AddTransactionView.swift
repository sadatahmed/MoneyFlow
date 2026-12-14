//
//  AddTransactionView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet for adding or editing an income/expense. Form state lives in `AddTransactionViewModel`.
struct AddTransactionView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: AddTransactionViewModel
    @FocusState private var isNoteFocused: Bool

    /// - Parameters:
    ///   - transaction: pass to edit; leave `nil` to add a new one.
    ///   - account: account to preselect when adding.
    ///   - type: starting type when adding.
    init(transaction: Transaction? = nil, account: Account? = nil, type: TransactionType = .expense) {
        _viewModel = StateObject(wrappedValue: AddTransactionViewModel(transaction: transaction, account: account, type: type))
    }

    private let categoryColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Picker("Type", selection: $viewModel.type) {
                        Text("Expense").tag(TransactionType.expense)
                        Text("Income").tag(TransactionType.income)
                    }
                    .pickerStyle(.segmented)

                    VStack(spacing: 4) {
                        AmountField(text: $viewModel.amount, autoFocus: !viewModel.isEditing)
                        if let hint = viewModel.balanceHint {
                            Text(hint)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    categorySection

                    accountSection

                    let usualNotes = viewModel.usualNotes
                    if !usualNotes.isEmpty {
                        usualNotesSection(usualNotes)
                            .transition(.opacity)
                    }

                    detailsSection

                    repeatSection
                }
                .padding(20)
                .animation(.snappy(duration: 0.2), value: viewModel.usualNotes)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle(viewModel.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                if isNoteFocused && !viewModel.typedNoteMatches.isEmpty {
                    ToolbarItem(placement: .keyboard) {
                        noteMatchesBar
                    }
                }
            }
            .primaryAction(viewModel.saveButtonTitle, isEnabled: viewModel.isFormValid) {
                if viewModel.save() { dismiss() }
            }
            .alert($viewModel.alert)
            .onChange(of: isNoteFocused) { _, focused in viewModel.noteFocusChanged(focused) }
            .sheet(isPresented: $viewModel.showAddCategory) {
                AddCategoryView { viewModel.category = $0 }
            }
        }
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormSectionTitle("Category")

            LazyVGrid(columns: categoryColumns, spacing: 10) {
                ForEach(viewModel.categoryOptions, id: \.self) { name in
                    ChoiceTile(
                        title: name,
                        icon: CategoryStyle.icon(for: name),
                        isSelected: viewModel.category == name
                    ) {
                        // Close the amount keyboard so the suggestions and the rest of the form show.
                        dismissKeyboard()
                        viewModel.category = name
                    }
                }
                ChoiceTile(title: "New", icon: "plus", isSelected: false) {
                    dismissKeyboard()
                    viewModel.showAddCategory = true
                }
            }
        }
    }

    /// Chips with the notes used most for the chosen category. Tapping one fills Note.
    private func usualNotesSection(_ notes: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Your usual \(viewModel.category) notes", systemImage: "clock.arrow.circlepath")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.leading, 4)
            ChipFlowLayout(spacing: 8) {
                ForEach(notes, id: \.self) { suggestion in
                    let isChosen = viewModel.isChosenNote(suggestion)
                    ChoiceChip(title: suggestion, icon: isChosen ? "checkmark" : nil, isSelected: isChosen) {
                        viewModel.chooseUsualNote(suggestion)
                    }
                    .accessibilityHint(isChosen ? "Clears the note" : "Uses this as the note")
                }
            }
        }
    }

    /// Past notes matching what's typed, in a bar on top of the keyboard.
    private var noteMatchesBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.typedNoteMatches, id: \.self) { suggestion in
                    Button {
                        viewModel.note = suggestion
                    } label: {
                        highlighted(suggestion, typed: viewModel.note)
                            .lineLimit(1)
                            .frame(maxWidth: 220)
                            .foregroundStyle(AppPalette.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color.secondarySystemGroupedBackground))
                            .overlay(Capsule().strokeBorder(AppPalette.hairline))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Use note \(suggestion)")
                }
            }
            .padding(.horizontal, 4)
        }
    }

    /// The suggestion with the typed letters in bold, where they match the start of the note or a word.
    private func highlighted(_ suggestion: String, typed: String) -> Text {
        let query = typed.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty,
              let range = suggestion.range(of: query, options: [.caseInsensitive, .anchored])
                ?? suggestion.range(of: " " + query, options: .caseInsensitive).map({ suggestion.index(after: $0.lowerBound)..<$0.upperBound })
        else { return Text(suggestion) }
        return Text(suggestion[..<range.lowerBound])
            + Text(suggestion[range]).bold()
            + Text(suggestion[range.upperBound...])
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormSectionTitle("Account")
            if viewModel.hasAccounts {
                ForEach(viewModel.accounts) { account in
                    OptionRow(
                        icon: account.accountType.icon,
                        title: account.wrappedName,
                        subtitle: "\(account.accountType.title) · \(account.balance.formattedCurrency)",
                        isSelected: viewModel.selectedAccount == account,
                        tag: accountTag(for: account)
                    ) {
                        viewModel.selectedAccount = account
                    }
                }
            } else {
                Text("Add an account first")
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
            }
        }
    }

    private func accountTag(for account: Account) -> OptionTag? {
        if viewModel.isShortOfFunds(account) { return OptionTag(text: "Not enough balance", isWarning: true) }
        if account.isDefault { return OptionTag(text: "Default") }
        return nil
    }

    private var detailsSection: some View {
        FormCard("Details") {
            FormRow(icon: "calendar", title: "Date") {
                DatePill(title: "Date", date: $viewModel.date)
            }
            FormDivider()
            FormRow(icon: "text.alignleft", title: "Note") {
                TextField("Optional", text: $viewModel.note)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.sentences)
                    .focused($isNoteFocused)
                    .submitLabel(.done)
                    .frame(maxWidth: 180)
            }
        }
    }

    private var repeatSection: some View {
        FormCard("Repeat", footer: viewModel.repeatFooter) {
            FormRow(icon: "repeat", title: "Repeats") {
                Menu {
                    Picker("Repeats", selection: $viewModel.repeatFrequency) {
                        Text("Never").tag(RecurringFrequency?.none)
                        ForEach(RecurringFrequency.allCases) { frequency in
                            Text(frequency.displayName).tag(Optional(frequency))
                        }
                    }
                } label: {
                    MenuValueLabel(text: viewModel.repeatFrequency?.displayName ?? "Never")
                }
            }
            if viewModel.repeatFrequency != nil {
                FormDivider()
                FormRow(icon: "flag.checkered", title: "End date") {
                    Toggle("End date", isOn: $viewModel.hasEndDate.animation())
                        .labelsHidden()
                }
                if viewModel.hasEndDate {
                    FormDivider()
                    FormRow(icon: "calendar.badge.clock", title: "Ends on") {
                        DatePill(title: "Ends on", date: $viewModel.endDate, range: viewModel.date...)
                    }
                }
            }
        }
        .animation(.snappy, value: viewModel.repeatFrequency)
    }
}

/// Lays chips out in rows, wrapping to the next row when one is full.
private struct ChipFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(subviews, width: width)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let used = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? used, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
                x += min(size.width, bounds.width) + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            let itemWidth = min(size.width, width)
            let needed = current.indices.isEmpty ? itemWidth : current.width + spacing + itemWidth
            if needed > width, !current.indices.isEmpty {
                rows.append(current)
                current = Row()
            }
            current.width = current.indices.isEmpty ? itemWidth : current.width + spacing + itemWidth
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}
