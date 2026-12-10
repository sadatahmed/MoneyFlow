//
//  DashboardHeader.swift
//  MoneyFlow
//

import SwiftUI

struct DashboardHeader: View {
    var onAdd: () -> Void
    @AppStorage(AppStorageKeys.userName) private var userName = ""

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Good night"
        }
    }

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                Text(userName.isEmpty ? greeting : "\(greeting), \(userName.split(separator: " ").first ?? "")")
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
            }

            Spacer()

            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(
                        Circle().fill(
                            LinearGradient(colors: AppPalette.heroColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                    )
                    .shadow(color: AppPalette.heroShadow, radius: 10, y: 5)
            }
            .accessibilityLabel("Add transaction")
        }
        .padding(.top, 8)
    }
}
