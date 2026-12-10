//
//  OnboardingViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Content and completion for the first-launch walkthrough.
@MainActor
final class OnboardingViewModel: ObservableObject {
    struct Page: Identifiable {
        let id = UUID()
        let title: String
        let description: String
        let imageName: String
    }

    let pages: [Page] = [
        Page(title: "All your money, one place",
             description: "Track bank accounts, mobile wallets, cash and cards in one place, with balances that update as you spend.",
             imageName: "building.columns.fill"),
        Page(title: "Budgets that keep pace",
             description: "Set a limit per category. MoneyFlow shows how much is safe to spend each day and warns you before you go over.",
             imageName: "chart.pie.fill"),
        Page(title: "Set it once",
             description: "Salary, rent and subscriptions can repeat automatically, so your records stay up to date without the busywork.",
             imageName: "repeat")
    ]

    /// 0..<pages.count are the intro pages; `pages.count` is the final "your name" page.
    @Published var currentPage = 0
    @Published var name = ""

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var pageCount: Int { pages.count + 1 }
    var isOnLastPage: Bool { currentPage == pages.count }
    var buttonTitle: String { isOnLastPage ? "Get Started" : "Continue" }

    func advance() {
        if isOnLastPage {
            complete()
        } else {
            currentPage += 1
        }
    }

    func skip() {
        currentPage = pages.count
    }

    /// Saves the name and marks onboarding as done; `RootView` switches to the main tabs.
    func complete() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            defaults.set(trimmed, forKey: AppStorageKeys.userName)
        }
        defaults.set(false, forKey: AppStorageKeys.isFirstLaunch)
    }
}
