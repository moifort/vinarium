import SwiftUI

/// One wine as a compact rectangular card on a cave row rail: the bottle framed close
/// on the left, the bordered tag of its one slot in the top trailing corner, and the small red
/// price tag to its left. In a cellar without slots the price takes the corner. No quantity is
/// drawn, only spoken.
struct CaveRailCard: View {
    let item: CaveCuveeCard.Item
    /// The bottle tapped: the one in the slot, or the first of the run.
    let bottleId: String
    /// The column ("05") on a single-row rail, the slot ("C08") on a multi-row block or cellar
    /// rail; in a large cellar, a run of neighbours ("08–10", "C08–10"). Nil without slots.
    let position: String?
    /// How many bottles stand there, spoken for a cellar without slots; nil on a grid.
    var count: Int? = nil
    /// They stand in a wine case, beside the slots: the count takes the slot's corner.
    var isCase = false
    /// Unique identifier suffix for this row, since one wine can appear on several rows.
    let rowId: String
    var onOpen: (String) -> Void = { _ in }
    var onTakeOut: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let width: CGFloat = 166
    static let height: CGFloat = 110

    var body: some View {
        Button { onOpen(bottleId) } label: {
            ZStack(alignment: .bottomLeading) {
                CaveCardArt(
                    artwork: item.artwork, style: item.style,
                    size: CGSize(width: Self.width, height: Self.height)
                )
                caption
            }
            .overlay(alignment: .topTrailing) {
                HStack(spacing: 3) {
                    if let price = item.price {
                        PriceTag(content: .price(price), compact: true)
                    }
                    if isCase, let count {
                        CaseLabel(text: "\(count) bouteilles")
                    } else if let position {
                        tag(position)
                            .id(position)
                            .transition(.cellarUpdate(reduceMotion: reduceMotion))
                    }
                }
                .padding([.top, .trailing], 9)
                .padding(.leading, 9)
                .accessibilityHidden(true)
            }
            .frame(width: Self.width, height: typeSize.isAccessibilitySize ? nil : Self.height)
            .frame(minHeight: Self.height)
            .clipShape(.rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(accessibilityText))
        .accessibilityIdentifier("cave-rail-card-\(rowId)-\(bottleId)")
        .contextMenu {
            Button("Sortir de la cave", systemImage: "arrow.up.circle", action: onTakeOut)
        }
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(verbatim: item.title)
                    .font(.subheadline.weight(.semibold))
                    .tracking(-0.4)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                if item.isFavorite {
                    Image(systemName: "heart.fill")
                        .font(.caption2)
                        .foregroundStyle(.red)
                        .accessibilityLabel(Text("Favori"))
                }
            }
            if let subtitle = item.subtitle {
                Text(verbatim: subtitle)
                    .font(.caption)
                    .tracking(-0.2)
                    .opacity(0.84)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.85)
            }
        }
        .allowsTightening(true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .padding(.bottom, 9)
        // Large text wraps upwards: it stops under the tags.
        .padding(.top, typeSize.isAccessibilitySize ? 40 : 0)
    }

    private func tag(_ position: String) -> some View {
        HomeWinePosition(position: .slot(position), compact: true, dense: true)
            .fixedSize()
            .background(
                colorScheme == .dark ? Color.black.opacity(0.32) : Color.white.opacity(0.34),
                in: .rect(cornerRadius: 4)
            )
            .foregroundStyle(Color(light: 0x68182F, dark: 0xFFFFFF))
    }

    private var accessibilityText: String {
        [
            item.title, item.isFavorite ? String(localized: "Favori") : nil, item.subtitle,
            position, item.price,
            count.flatMap { $0 > 1 ? String(localized: "\($0) bouteilles en cave") : nil },
        ]
            .compactMap(\.self)
            .joined(separator: ", ")
    }
}

extension Color {
    /// The ground of the move's sheet, the elevated one in the dark: what is flattened away
    /// from the sheet cannot read it from there.
    static let moveSheet = Color(light: 0xF2F2F7, dark: 0x1C1C1E)
}

/// The row index tab perched on the leading edge of a rail (variant B): flush with
/// the screen's left border, rounded on the right, and echoing the bordered column tags.
/// Flattened once per label/appearance so scrolling rails never pay a live `.shadow`
/// offscreen pass per row.
struct CaveRowTab: View {
    let label: String
    /// Over a sheet, whose ground is not the screen's.
    var onSheet = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    private static let shadowPadLeading: CGFloat = 0
    private static let shadowPadTop: CGFloat = 3
    private static let shadowPadTrailing: CGFloat = 5
    private static let shadowPadBottom: CGFloat = 6

    var body: some View {
        Group {
            if let image = Self.cachedImage(label: label, onSheet: onSheet, colorScheme: colorScheme, displayScale: displayScale) {
                Image(uiImage: image)
                    .padding(.top, -Self.shadowPadTop)
            } else {
                Self.liveTab(label: label, onSheet: onSheet, colorScheme: colorScheme)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func liveTab(label: String, onSheet: Bool, colorScheme: ColorScheme) -> some View {
        let ground = onSheet ? Color.moveSheet : Color(.systemBackground)
        let tint = Color(light: 0x68182F, dark: 0xFFFFFF)
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 0, bottomLeadingRadius: 0,
            bottomTrailingRadius: 6, topTrailingRadius: 6, style: .continuous
        )
        return Text(verbatim: label)
            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
            .tracking(-0.2)
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .frame(minWidth: 25, minHeight: 20)
            .background(ground.opacity(colorScheme == .dark ? 0.90 : 0.94), in: shape)
            .overlay {
                // Keep the left edge open so the tab sits flush against the screen border.
                shape
                    .strokeBorder(tint.opacity(colorScheme == .dark ? 0.50 : 0.60), lineWidth: 1)
                    .padding(.leading, -1)
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.08), radius: 3, x: 1, y: 1.5)
    }

    private struct CacheKey: Hashable {
        let label: String
        let onSheet: Bool
        let dark: Bool
        let scale: Int
    }

    @MainActor private static var imageCache: [CacheKey: UIImage] = [:]

    @MainActor
    private static func cachedImage(label: String, onSheet: Bool, colorScheme: ColorScheme, displayScale: CGFloat) -> UIImage? {
        let scale = max(1, Int(displayScale.rounded()))
        let key = CacheKey(label: label, onSheet: onSheet, dark: colorScheme == .dark, scale: scale)
        if let hit = imageCache[key] { return hit }
        let renderer = ImageRenderer(
            content: liveTab(label: label, onSheet: onSheet, colorScheme: colorScheme)
                .padding(.leading, shadowPadLeading)
                .padding(.top, shadowPadTop)
                .padding(.trailing, shadowPadTrailing)
                .padding(.bottom, shadowPadBottom)
                .environment(\.colorScheme, colorScheme)
                .environment(\.displayScale, CGFloat(scale))
        )
        renderer.scale = CGFloat(scale)
        guard let image = renderer.uiImage else { return nil }
        if imageCache.count >= 128 { imageCache.removeAll(keepingCapacity: true) }
        imageCache[key] = image
        return image
    }
}

#Preview("Cartes de rail") {
    let item = CaveCuveeCard.Item.previews[0]
    let white = CaveCuveeCard.Item.previews[1]
    VStack(alignment: .leading, spacing: 20) {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 10) {
                CaveRailCard(item: item, bottleId: item.wineId, position: "01", rowId: "A")
                CaveRailCard(item: white, bottleId: white.wineId, position: "02", rowId: "A")
            }
            .padding(.leading, 14)
            CaveRowTab(label: "A")
                .offset(y: -10)
        }
        ZStack(alignment: .topLeading) {
            HStack(spacing: 10) {
                CaveRailCard(item: item, bottleId: item.wineId, position: "C08–10", rowId: "A-E")
            }
            .padding(.leading, 14)
            CaveRowTab(label: "A–E")
                .offset(y: -10)
        }
        CaveRailCard(item: white, bottleId: white.wineId, position: nil, count: 3, rowId: "open")
            .padding(.leading, 14)
        CaveRailCard(item: item, bottleId: item.wineId, position: nil, count: 6, isCase: true, rowId: "case")
            .padding(.leading, 14)
    }
    .padding(.vertical, 24)
}
