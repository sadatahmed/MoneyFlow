//
//  RecurringTransactionsView.swift
//  MoneyFlow
//

import SwiftUI

/// Every repeating income and expense, with when each one is next due.
struct RecurringTransactionsView: View {
    @StateObject private var viewModel = RecurringTransactionsViewModel()

    var body: some View {
        List {
            if !viewModel.schedules.isEmpty {
                Section {
                    LabeledContent("Monthly impact") {
                        Text((viewModel.monthlyNet > 0 ? "+" : "") + viewModel.monthlyNet.formattedCurrency)
                            .font(.headline)
                            .monospacedDigit()
                    }
                } footer: {
                    Text("Repeats are recorded automatically when they fall due. Swipe left to stop one; entries already recorded are kept.")
                }
            }

            Section {
                ForEach(viewModel.sortedSchedules) { schedule in
                    RecurringRow(schedule: schedule)
                        .swipeActions {
                            Button(role: .destructive) {
                                viewModel.stop(schedule)
                            } label: {
                                Text("Stop")
                            }
                        }
                }
            }
        }
        .navigationTitle("Repeating")
        .overlay {
            if viewModel.schedules.isEmpty {
                EmptyStateView(
                    title: "Nothing Repeats Yet",
                    message: "Turn on Repeat when adding a salary, rent or subscription, and it is recorded for you each time.",
                    systemImage: "repeat"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.systemGroupedBackground.ignoresSafeArea())
            }
        }
        .alert($viewModel.alert)
    }
}

private struct RecurringRow: View {
    @ObservedObject var schedule: RecurringTransaction

    private var nextText: String {
        guard let next = schedule.nextOccurrence() else { return "Ended" }
        return "Next \(RelativeDay.label(for: next))"
    }

    var body: some View {
        let transaction = schedule.transaction
        HStack(spacing: 12) {
            IconBadge(systemName: CategoryStyle.icon(for: transaction?.wrappedCategory ?? ""))
            VStack(alignment: .leading, spacing: 3) {
                Text(transaction?.wrappedNote.isEmpty == false ? transaction!.wrappedNote : transaction?.wrappedCategory ?? "")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(schedule.wrappedFrequency.displayName) · \(nextText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(transaction?.signedAmountText ?? "")
                .font(.system(.subheadline, weight: .bold))
                .monospacedDigit()
        }
        .padding(.vertical, 2)
    }
}
