//
//  CategoryTreemapCard.swift
//  MoneyFlow
//

import SwiftUI

struct CategoryTreemapCard: View {
    let slices: [CategorySlice]
    let scope: String

    private var total: Double { slices.reduce(0) { $0 + $1.amount } }

    /// A single category doesn't need a tall canvas; grow with the number of tiles.
    private var treemapHeight: CGFloat {
        switch slices.count {
        case 1: return 140
        case 2: return 180
        default: return 230
        }
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader("Where it went", subtitle: "Spending by category · \(scope)") {
                    if total > 0 {
                        Text(total.formattedCurrency)
                            .font(.system(.subheadline, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppPalette.ink)
                    }
                }

                if slices.isEmpty {
                    PlaceholderView(icon: "square.grid.2x2", message: "No spending to map yet")
                } else {
                    GeometryReader { geo in
                        let rects = TreemapLayout.rects(
                            for: slices.map(\.amount),
                            in: CGRect(origin: .zero, size: geo.size)
                        )
                        let tiles = zip(slices, rects).enumerated().map {
                            TreemapTileItem(slice: $1.0, rect: $1.1, rank: $0)
                        }
                        ZStack(alignment: .topLeading) {
                            ForEach(tiles) { tile in
                                let frame = tile.rect.insetBy(dx: 2.5, dy: 2.5)
                                TreemapTile(slice: tile.slice, size: frame.size, rank: tile.rank, count: tiles.count)
                                    .frame(width: max(frame.width, 0), height: max(frame.height, 0))
                                    .position(x: frame.midX, y: frame.midY)
                            }
                        }
                    }
                    .frame(height: treemapHeight)
                }
            }
        }
    }
}

struct TreemapTileItem: Identifiable {
    var id: String { slice.id }
    let slice: CategorySlice
    let rect: CGRect
    let rank: Int
}

/// Tiles are shaded by rank: the biggest category is solid ink, smaller ones fade towards light grey.
struct TreemapTile: View {
    let slice: CategorySlice
    let size: CGSize
    let rank: Int
    let count: Int

    private var tone: Double {
        guard count > 1 else { return 1 }
        return 1 - Double(rank) / Double(count - 1) * 0.8
    }

    private var textColor: Color {
        tone >= 0.5 ? AppPalette.inverseInk : AppPalette.ink
    }

    /// The icon shrinks, then disappears, on shorter tiles so the name, amount and share always fit.
    private var iconSize: CGFloat? {
        if size.height >= 130 { return 44 }
        if size.height >= 125 { return 34 }
        return nil
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [AppPalette.ink.opacity(tone), AppPalette.ink.opacity(tone * 0.8)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay { TileTexture(symbol: CategoryStyle.icon(for: slice.name), color: textColor, size: size) }
            .overlay(alignment: .topLeading) {
                content
                    .foregroundStyle(textColor)
                    .padding(size.width >= 90 ? 12 : 6)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var content: some View {
        let percent = slice.share.formatted(.percent.precision(.fractionLength(0)))
        if size.width >= 96 && size.height >= 84 {
            VStack(alignment: .leading, spacing: 2) {
                if let iconSize {
                    Image(systemName: CategoryStyle.icon(for: slice.name))
                        .font(.system(size: iconSize * 0.55))
                        .frame(width: iconSize, height: iconSize)
                        .background(textColor.opacity(0.18), in: Circle())
                }
                Spacer(minLength: 4)
                Text(slice.name)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                Text(slice.amount.formattedCurrency)
                    .font(.system(.headline, weight: .bold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(percent)
                    .font(.caption2.weight(.semibold))
                    .opacity(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else if size.width >= 40 && size.height >= 40 {
            VStack(alignment: .leading, spacing: 2) {
                Image(systemName: CategoryStyle.icon(for: slice.name))
                    .font(.system(size: 18))
                Text(percent)
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)
            }
        }
    }
}

/// Decoration behind a tile's text, drawn in the text's colour so it reads on light and dark tiles:
/// soft rings curving in from the top-right corner (like the balance card's circles) and a large,
/// tilted, faded copy of the category's icon peeking from the bottom-right.
private struct TileTexture: View {
    let symbol: String
    let color: Color
    let size: CGSize

    var body: some View {
        let w = size.width
        ZStack(alignment: .topLeading) {
            ring(radius: w * 0.29, filled: true)
            ring(radius: w * 0.5, filled: false)
            ring(radius: w * 0.75, filled: false)
            // Tiny tiles only get the rings: a shape that small would just look like a smudge.
            if size.width >= 40 && size.height >= 40 {
                let glyph = min(size.width, size.height) * 0.85
                Image(systemName: symbol)
                    .font(.system(size: glyph * 0.8))
                    .foregroundStyle(color.opacity(0.09))
                    .frame(width: glyph, height: glyph)
                    .rotationEffect(.degrees(-14))
                    .position(x: size.width - glyph / 2 + size.width * 0.12, y: size.height - glyph / 2 + size.height * 0.10)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func ring(radius: CGFloat, filled: Bool) -> some View {
        let center = CGPoint(x: size.width * 1.02, y: size.width * 0.12)
        Group {
            if filled {
                Circle().fill(color.opacity(0.05))
            } else {
                Circle().stroke(color.opacity(0.10), lineWidth: 1.5)
            }
        }
        .frame(width: radius * 2, height: radius * 2)
        .position(center)
    }
}

/// Squarified treemap layout (Bruls, Huizing & van Wijk). Values must be sorted descending.
enum TreemapLayout {
    static func rects(for values: [Double], in bounds: CGRect) -> [CGRect] {
        let total = values.reduce(0, +)
        guard total > 0, bounds.width > 0, bounds.height > 0 else { return values.map { _ in .zero } }

        let scale = bounds.width * bounds.height / CGFloat(total)
        let areas = values.map { CGFloat($0) * scale }
        var result: [CGRect] = []
        var remaining = bounds
        var row: [CGFloat] = []
        var index = 0

        while index < areas.count {
            let area = areas[index]
            let side = min(remaining.width, remaining.height)
            if row.isEmpty || worstRatio(row + [area], side: side) <= worstRatio(row, side: side) {
                row.append(area)
                index += 1
            } else {
                result += place(row, in: &remaining)
                row = []
            }
        }
        if !row.isEmpty {
            result += place(row, in: &remaining)
        }
        return result
    }

    private static func worstRatio(_ row: [CGFloat], side: CGFloat) -> CGFloat {
        let sum = row.reduce(0, +)
        guard sum > 0, side > 0, let largest = row.max(), let smallest = row.min(), smallest > 0 else { return .infinity }
        let sumSquared = sum * sum
        let sideSquared = side * side
        return max(sideSquared * largest / sumSquared, sumSquared / (sideSquared * smallest))
    }

    private static func place(_ row: [CGFloat], in rect: inout CGRect) -> [CGRect] {
        let sum = row.reduce(0, +)
        var rects: [CGRect] = []
        if rect.width >= rect.height {
            let width = sum / rect.height
            var y = rect.minY
            for area in row {
                let height = area / width
                rects.append(CGRect(x: rect.minX, y: y, width: width, height: height))
                y += height
            }
            rect = CGRect(x: rect.minX + width, y: rect.minY, width: rect.width - width, height: rect.height)
        } else {
            let height = sum / rect.width
            var x = rect.minX
            for area in row {
                let width = area / height
                rects.append(CGRect(x: x, y: rect.minY, width: width, height: height))
                x += width
            }
            rect = CGRect(x: rect.minX, y: rect.minY + height, width: rect.width, height: rect.height - height)
        }
        return rects
    }
}
