//
//  AppPalette.swift
//  MoneyFlow
//

import SwiftUI

/// The app's monochrome palette: black, white and the greys between them.
/// Income and spending are told apart by tone (solid ink vs grey) and by +/− signs, never by hue.
/// The single exception is `warning`, kept for states the user must not miss (over budget, delete).
enum AppPalette {
    /// Primary ink: black in light mode, white in dark mode.
    static let ink = Color.primary
    /// The page colour, used for text and halos drawn on top of solid ink.
    static let inverseInk = Color(UIColor.systemBackground)
    static let income = Color.primary
    static let expense = Color.primary.opacity(0.3)
    static let muted = Color.primary.opacity(0.07)
    static let hairline = Color.primary.opacity(0.08)
    static let warning = Color(UIColor.systemRed)

    /// The hero surfaces stay dark in both modes. In dark mode they lift to charcoal
    /// so they still separate from the black page.
    static let heroColors: [Color] = [
        adaptive(light: UIColor(white: 0.04, alpha: 1), dark: UIColor(white: 0.26, alpha: 1)),
        adaptive(light: UIColor(white: 0.17, alpha: 1), dark: UIColor(white: 0.15, alpha: 1)),
        adaptive(light: UIColor(white: 0.33, alpha: 1), dark: UIColor(white: 0.09, alpha: 1))
    ]
    static let heroGradient = LinearGradient(colors: heroColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    static let heroShadow = Color.black.opacity(0.22)

    /// Solid icon tiles (quick actions, form previews). Near-black in light mode; in dark mode a
    /// near-white tile, since a dark tile would disappear into the dark card behind it.
    static let badgeFill = LinearGradient(
        colors: [
            adaptive(light: UIColor(white: 0.04, alpha: 1), dark: UIColor(white: 1, alpha: 1)),
            adaptive(light: UIColor(white: 0.17, alpha: 1), dark: UIColor(white: 0.89, alpha: 1)),
            adaptive(light: UIColor(white: 0.33, alpha: 1), dark: UIColor(white: 0.78, alpha: 1))
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    /// Glyph colour on `badgeFill`.
    static let onBadge = adaptive(light: .white, dark: .black)

    /// Distinct greys for up to `count` series (charts with several slices), darkest first.
    static func shade(_ index: Int, of count: Int) -> Color {
        guard count > 1 else { return ink }
        let step = 0.7 / Double(count - 1)
        return Color.primary.opacity(0.9 - step * Double(index))
    }

    static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

/// The icon for any category: the one picked in Settings → Categories, else one suggested from its name.
enum CategoryStyle {
    static func icon(for name: String) -> String {
        let key = CategoryIconStore.shared.choices[name.trimmingCharacters(in: .whitespaces).lowercased()]
        return CategoryIconCatalog.option(key)?.symbol ?? suggestedIcon(for: name)
    }

    static func suggestedIcon(for name: String) -> String {
        CategoryIconCatalog.option(CategoryIconCatalog.suggestedKey(for: name))?.symbol ?? "tag.fill"
    }
}
