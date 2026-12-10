//
//  RecentActivityCard.swift
//  MoneyFlow
//

import SwiftUI

struct RecentActivityCard: View {
    let recent: [Transaction]
    /// Every transaction grouped by day, for the "See all" screen.
    let allGroupedByDay: [(date: Date, transactions: [Transaction])]

    @State private var selected: Transaction?

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader("Recent activity") {
                    NavigationLink {
                        TransactionsListView(transactions: allGroupedByDay)
                            .navigationTitle("All Transactions")
                    } label: {
                        HStack(spacing: 2) {
                            Text("See all")
                                .font(.subheadline.weight(.semibold))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .frame(width: 18, height: 18)
                        }
                        .foregroundStyle(AppPalette.ink)
                    }
                }

                if recent.isEmpty {
                    PlaceholderView(icon: "tray", message: "No transactions yet")
                } else {
                    VStack(spacing: 0) {
                        ForEach(recent) { transaction in
                            Button { selected = transaction } label: {
                                TransactionRow(transaction: transaction)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                            if transaction != recent.last {
                                Divider().padding(.leading, 70)
                            }
                        }
                    }
                }
            }
        }
        .sheet(item: $selected) { TransactionDetailSheet(transaction: $0) }
    }
}
