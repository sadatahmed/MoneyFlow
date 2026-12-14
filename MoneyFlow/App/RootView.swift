//
//  RootView.swift
//  MoneyFlow
//

import SwiftUI

/// Shows onboarding on first launch, then the main tabs. Applies app-wide preferences.
struct RootView: View {
    @AppStorage(AppStorageKeys.isFirstLaunch) private var isFirstLaunch = true
    @AppStorage(AppStorageKeys.appearance) private var appearance = AppearanceMode.system.rawValue
    @AppStorage(AppStorageKeys.currencyCode) private var currencyCode = ""

    var body: some View {
        Group {
            if isFirstLaunch {
                OnboardingView()
            } else {
                MainTabView()
                    // Amounts are formatted on render; rebuilding the tabs shows the new currency everywhere.
                    .id(currencyCode)
            }
        }
        .tint(AppPalette.ink)
        .preferredColorScheme(AppearanceMode(rawValue: appearance)?.colorScheme)
    }
}

private extension AppearanceMode {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
