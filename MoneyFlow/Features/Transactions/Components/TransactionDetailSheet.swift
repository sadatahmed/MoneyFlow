//
//  TransactionDetailSheet.swift
//  MoneyFlow
//

import SwiftUI

/// Details of one transaction, with Edit and Delete.
struct TransactionDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: TransactionDetailViewModel

    init(transaction: Transaction) {
        _viewModel = StateObject(wrappedValue: TransactionDetailViewModel(transaction: transaction))
    }

    private var transaction: Transaction { viewModel.transaction }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header

                    FormCard {
                        FormRow(icon: "arrow.up.arrow.down", title: "Type") {
                            Text(viewModel.typeTitle).foregroundStyle(.secondary)
                        }
                        FormDivider()
                        FormRow(icon: "creditcard.fill", title: "Account") {
                            Text(transaction.account?.wrappedName ?? "—").foregroundStyle(.secondary)
                        }
                        FormDivider()
                        FormRow(icon: "calendar", title: "Date") {
                            Text(transaction.wrappedDate.appFormatted("d MMMM, yyyy"))
                                .foregroundStyle(.secondary)
                        }
                        if let repeatSummary = viewModel.repeatSummary {
                            FormDivider()
                            FormRow(icon: "repeat", title: "Repeats") {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(repeatSummary).foregroundStyle(.secondary)
                                    if let next = viewModel.nextRepeat {
                                        Text("Next: \(next.appFormatted("MMM d"))")
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                            }
                        }
                    }

                    if !transaction.wrappedNote.isEmpty {
                        FormCard("Note") {
                            Text(transaction.wrappedNote)
                                .foregroundStyle(AppPalette.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                        }
                    }

                    HStack(spacing: 12) {
                        if viewModel.canEdit {
                            Button {
                                viewModel.showingEdit = true
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                        Button {
                            viewModel.showingDeleteConfirmation = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .buttonStyle(SecondaryButtonStyle(isDestructive: true))
                    }
                }
                .padding(20)
            }
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle("Transaction")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $viewModel.showingEdit) {
                AddTransactionView(transaction: transaction)
            }
            .alert("Delete this transaction?", isPresented: $viewModel.showingDeleteConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    if viewModel.delete() { dismiss() }
                }
            } message: {
                Text(viewModel.deleteMessage)
            }
            .alert($viewModel.alert)
        }
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        VStack(spacing: 10) {
            IconBadge(systemName: CategoryStyle.icon(for: transaction.wrappedCategory), size: 60, filled: true)
            Text(transaction.wrappedCategory)
                .font(.headline)
                .foregroundStyle(.secondary)
            Text(transaction.signedAmountText)
                .font(.system(size: 40, weight: .bold))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}
