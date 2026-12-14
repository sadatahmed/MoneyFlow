//
//  MainTabView.swift
//  MoneyFlow
//

import SwiftUI

/// The app's five tabs. Holds only navigation state; each tab owns its view model.
struct MainTabView: View {
    @State private var selectedTab = 0

    init() {
        // Every tab's icon and title is drawn in ink, selected or not, like the Android tab bar.
        // Only on the floating iOS 26 bar, which marks the selected tab with its own highlight;
        // older bars show the selection by colour alone.
        if #available(iOS 26, *) {
            UITabBar.appearance().unselectedItemTintColor = .label
        }
    }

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
        .tint(AppPalette.ink)
    }
}
