//
//  InsightStrip.swift
//  MoneyFlow
//

import SwiftUI

struct InsightStrip: View {
    let insights: [Insight]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(insights) { insight in
                    InsightPill(insight: insight)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        .padding(.horizontal, -16)
    }
}

struct InsightPill: View {
    let insight: Insight

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            IconBadge(systemName: insight.icon, size: 48, largeGlyph: true)

            VStack(alignment: .leading, spacing: 2) {
                Text(insight.value)
                    .font(.system(.title3, weight: .bold).monospacedDigit())
                    .foregroundStyle(AppPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(insight.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.ink)
                    .lineLimit(1)
                Text(insight.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(width: 140, alignment: .leading)
        .padding(14)
        .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 10, y: 4)
    }
}
