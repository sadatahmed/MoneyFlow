//
//  AppCard.swift
//  MoneyFlow
//

import SwiftUI

/// The rounded surface every card in the app sits on.
struct AppCard<Content: View>: View {
    var padding: CGFloat = 18
    let content: Content

    init(padding: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: Color.black.opacity(0.04), radius: 12, x: 0, y: 6)
    }
}

/// Title (and optional subtitle) above a card's content, with an optional trailing control.
struct SectionHeader<Trailing: View>: View {
    let title: String
    let subtitle: String?
    let trailing: Trailing

    init(_ title: String, subtitle: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .contentTransition(.opacity)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

/// Small "nothing here yet" message inside a card.
struct PlaceholderView: View {
    let icon: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.tertiary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

/// An SF Symbol on a soft rounded square. `filled` uses the dark hero surface instead.
///
/// `badge` adds a small round marker on the top-right corner (e.g. "repeats"), so a status is
/// visible without reading the row; `badgeColor` paints it in a status colour (red for
/// "over budget") with a white glyph. `largeGlyph` draws the symbol larger, for rows where the
/// icon leads the eye.
struct IconBadge: View {
    let systemName: String
    var size: CGFloat = 42
    var filled = false
    var largeGlyph = false
    var badge: String?
    var badgeColor: Color?

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * (largeGlyph ? 0.42 : 0.38)))
            .foregroundStyle(filled ? AppPalette.onBadge : AppPalette.ink)
            .frame(width: size, height: size)
            .background {
                RoundedRectangle(cornerRadius: size * 0.31, style: .continuous)
                    .fill(filled ? AnyShapeStyle(AppPalette.badgeFill) : AnyShapeStyle(AppPalette.muted))
            }
            .overlay(alignment: .topTrailing) {
                if let badge {
                    let badgeSize = max(size * 0.42, 16)
                    Image(systemName: badge)
                        .font(.system(size: badgeSize * 0.5, weight: .bold))
                        .foregroundStyle(badgeColor != nil ? Color.white : AppPalette.inverseInk)
                        .frame(width: badgeSize - 4, height: badgeSize - 4)
                        .background(Circle().fill(badgeColor ?? AppPalette.ink))
                        .padding(2)
                        .background(Circle().fill(Color.secondarySystemGroupedBackground))
                        .offset(x: badgeSize * 0.3, y: -badgeSize * 0.3)
                }
            }
    }
}
