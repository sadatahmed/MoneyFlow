//
//  MainTabView.swift
//  MoneyFlow
//

import SwiftUI

/// The app's five tabs. Holds only navigation state; each tab owns its view model.
struct MainTabView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView()
                .tabItem { Label("Dashboard", systemImage: "chart.pie.fill") }
                .tag(0)

            BudgetView()
                .tabItem { Label("Budgets", systemImage: "chart.bar.fill") }
                .tag(1)

            TransactionsView()
                .tabItem { Label("Transactions", systemImage: "list.bullet") }
                .tag(2)

            AccountsView()
                .tabItem { Label("Accounts", systemImage: "creditcard.fill") }
                .tag(3)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gear") }
                .tag(4)
        }
    }
}
