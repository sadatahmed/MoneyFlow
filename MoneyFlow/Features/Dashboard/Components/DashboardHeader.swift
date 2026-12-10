//
//  DashboardHeader.swift
//  MoneyFlow
//

import SwiftUI

/// Date and a time-of-day greeting with the user's first name.
struct DashboardHeader: View {
    @AppStorage(AppStorageKeys.userName) private var userName = ""

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Good night"
        }
    }

    /// The first word of the saved name, split on any whitespace.
    private var firstName: String {
        userName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .first
            .map(String.init) ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .lineLimit(1)
            Text(firstName.isEmpty ? greeting : "\(greeting), \(firstName)")
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .font(.system(.largeTitle, weight: .bold))
                .foregroundStyle(AppPalette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }
}
