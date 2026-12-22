import SwiftUI

/// One wine as a compact rectangular card on a cave row rail: the bottle framed close
/// on the left, bordered column or slot tags in the top trailing corner, and no
/// quantity ribbon: the tags already carry how many bottles sit on the row. In a cellar
/// without slots the corner holds the red count tag instead, from two bottles.
struct CaveRailCard: View {
    let item: CaveCuveeCard.Item
    /// The bottle tapped on this row (the row's first bottle for this wine).
    let bottleId: String
    /// Column runs ("01", "05", "01–03") on a single-row rail, or full runs ("C08–10")
    /// on a multi-row block or cellar rail.
    let positions: [String]
    /// How many bottles stand there, for a cellar without slots; nil on a grid.
    var count: Int? = nil
    /// Unique identifier suffix for this row, since one wine can appear on several rows.
    let rowId: String
    var onOpen: (String) -> Void = { _ in }
    var onTakeOut: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.displayScale) private var displayScale

    static let width: CGFloat = 166
    static let height: CGFloat = 110
    /// The bottle's drawn height, cropped by the card to its label.
    static let bottleHeight: CGFloat = 204

    var body: some View {
        Button { onOpen(bottleId) } label: {
            ZStack(alignment: .bottomLeading) {
                art
                caption
            }
            .overlay(alignment: .topTrailing) {
                if !positions.isEmpty {
                    tags
                        .frame(maxWidth: Self.width * 0.60, alignment: .trailing)
                        .padding(.top, 9)
                        .padding(.trailing, 9)
                        .accessibilityHidden(true)
                } else if let count, count > 1 {
                    CellarCountTag(count: count)
                        .padding(.top, 9)
                        .padding(.trailing, 9)
                }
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

    /// The backdrop and the tilted bottle, flattened into one cached bitmap: drawn
    /// live, each card cost a blurred shadow, a gradient mask and two elliptical
    /// gradients composited on every frame, and a cave of rails scrolled at 20 fps.
    private var art: some View {
        // ImageRenderer takes a synchronous snapshot. Resolve the label in
        // the live view first so a new crop also updates the flattened card.
        HybridBottleStyle(style: item.artwork.style) { style in
            if !typeSize.isAccessibilitySize,
               let image = Self.cachedArt(item.artwork, style: style, colorScheme: colorScheme, displayScale: displayScale) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: Self.width, height: Self.height)
            } else {
                Self.liveArt(item.artwork, style: style)
            }
        }
    }

    private static func liveArt(_ artwork: HomeWineList.Item, style: BottleArtwork.Style) -> some View {
        ZStack {
            HomeWineBackdrop(tint: artwork.tint, square: true)
            illustration(artwork, style: style)
        }
    }

    // MARK: - Raster cache

    private struct ArtKey: Hashable {
        let style: BottleArtwork.Style
        let producer: String?
        let name: String
        let vintage: Int?
        let appellation: String?
        let tint: String
        let dark: Bool
        let scale: Int
    }

    private final class ArtKeyBox: NSObject {
        let key: ArtKey
        init(_ key: ArtKey) { self.key = key }
        override var hash: Int { key.hashValue }
        override func isEqual(_ object: Any?) -> Bool { (object as? ArtKeyBox)?.key == key }
    }

    @MainActor private static let artCache: NSCache<ArtKeyBox, UIImage> = {
        let cache = NSCache<ArtKeyBox, UIImage>()
        cache.countLimit = 400
        cache.totalCostLimit = 96 * 1024 * 1024
        return cache
    }()

    @MainActor
    private static func cachedArt(
        _ artwork: HomeWineList.Item, style: BottleArtwork.Style, colorScheme: ColorScheme, displayScale: CGFloat
    ) -> UIImage? {
        let scale = max(1, Int(displayScale.rounded()))
        let key = ArtKeyBox(ArtKey(
            style: style.bitmapKey, producer: artwork.producer, name: artwork.name,
            vintage: artwork.vintage, appellation: artwork.appellation,
            tint: String(describing: artwork.tint), dark: colorScheme == .dark, scale: scale
        ))
        if let hit = artCache.object(forKey: key) { return hit }
        let renderer = ImageRenderer(
            content: liveArt(artwork, style: style)
                .frame(width: width, height: height)
                .clipped()
                .environment(\.colorScheme, colorScheme)
                .environment(\.displayScale, CGFloat(scale))
        )
        renderer.scale = CGFloat(scale)
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return nil }
        artCache.setObject(image, forKey: key, cost: Int(width * height) * scale * scale * 4)
        return image
    }

    /// Flattens the cards a cave is about to show, one per frame, so neither the first
    /// scroll nor a swipe along a row stops to draw them.
    @MainActor
    static func prewarm(_ artworks: [HomeWineList.Item], colorScheme: ColorScheme, displayScale: CGFloat) async {
        for artwork in artworks {
            if Task.isCancelled { return }
            _ = cachedArt(artwork, style: artwork.style, colorScheme: colorScheme, displayScale: displayScale)
            await Task.yield()
        }
    }

    private static func illustration(_ item: HomeWineList.Item, style: BottleArtwork.Style) -> some View {
        GeometryReader { geometry in
            let size = geometry.size
            let height = bottleHeight
            let scale = height / 300
            let label = style.labelCenter
            BottleArtwork(
                style: style, producer: item.producer, name: item.name,
                vintage: item.vintage, appellation: item.appellation,
                height: height, legible: true
            )
            .rotationEffect(
                .degrees(12),
                anchor: UnitPoint(x: label.x / style.canvasWidth, y: label.y / 300)
            )
            .position(
                x: size.width * 0.23 + style.canvasWidth * scale / 2 - label.x * scale,
                y: size.height * 0.40 + height / 2 - label.y * scale
            )
            .mask {
                LinearGradient(
                    stops: [.init(color: .black, location: 0.44), .init(color: .clear, location: 0.74)],
                    startPoint: .top, endPoint: .bottom
                )
            }
        }
        .clipped()
        .allowsHitTesting(false)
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
    }

    private var tags: some View {
        let shown = min(2, positions.count)
        let tint = Color(light: 0x68182F, dark: 0xFFFFFF)
        let fill = colorScheme == .dark ? Color.black.opacity(0.32) : Color.white.opacity(0.34)
        return ViewThatFits(in: .horizontal) {
            ForEach((1...max(1, shown)).reversed(), id: \.self) { count in
                HStack(spacing: 3) {
                    ForEach(positions.prefix(count), id: \.self) { position in
                        HomeWinePosition(position: .slot(position), compact: true, dense: true)
                            .background(fill, in: .rect(cornerRadius: 4))
                    }
                    if positions.count > count {
                        Text(verbatim: "+\(positions.count - count)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 4)
                            .frame(minHeight: 20)
                            .background(fill, in: .rect(cornerRadius: 4))
                            .overlay {
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(tint.opacity(0.56), lineWidth: 1)
                            }
                    }
                }
                .fixedSize()
            }
        }
        .foregroundStyle(tint)
    }

    private var accessibilityText: String {
        let slotText = positions.joined(separator: ", ")
        return [
            item.title, item.isFavorite ? String(localized: "Favori") : nil, item.subtitle,
            slotText.isEmpty ? nil : slotText,
            count.flatMap { $0 > 1 ? String(localized: "\($0) bouteilles en cave") : nil },
        ]
            .compactMap(\.self)
            .joined(separator: ", ")
    }
}

/// The row index tab perched on the leading edge of a rail (variant B): flush with
/// the screen's left border, rounded on the right, and echoing the bordered column tags.
struct CaveRowTab: View {
    let label: String

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let tint = Color(light: 0x68182F, dark: 0xFFFFFF)
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 0, bottomLeadingRadius: 0,
            bottomTrailingRadius: 6, topTrailingRadius: 6, style: .continuous
        )
        Text(verbatim: label)
            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
            .tracking(-0.2)
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .frame(minWidth: 25, minHeight: 20)
            .background(Color(.systemBackground).opacity(colorScheme == .dark ? 0.90 : 0.94), in: shape)
            .overlay {
                // Keep the left edge open so the tab sits flush against the screen border.
                shape
                    .strokeBorder(tint.opacity(colorScheme == .dark ? 0.50 : 0.60), lineWidth: 1)
                    .padding(.leading, -1)
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.08), radius: 3, x: 1, y: 1.5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview("Cartes de rail") {
    let item = CaveCuveeCard.Item.previews[0]
    let white = CaveCuveeCard.Item.previews[1]
    VStack(alignment: .leading, spacing: 20) {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 10) {
                CaveRailCard(item: item, bottleId: item.wineId, positions: ["01", "05"], rowId: "A")
                CaveRailCard(item: white, bottleId: white.wineId, positions: ["02"], rowId: "A")
            }
            .padding(.leading, 14)
            CaveRowTab(label: "A")
                .offset(y: -10)
        }
        ZStack(alignment: .topLeading) {
            HStack(spacing: 10) {
                CaveRailCard(item: item, bottleId: item.wineId, positions: ["C08–10"], rowId: "A-E")
            }
            .padding(.leading, 14)
            CaveRowTab(label: "A–E")
                .offset(y: -10)
        }
        CaveRailCard(item: white, bottleId: white.wineId, positions: [], count: 3, rowId: "open")
            .padding(.leading, 14)
    }
    .padding(.vertical, 24)
}
