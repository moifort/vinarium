import SwiftUI

/// One wine as a compact rectangular card on a cave row rail: the bottle framed close
/// on the left, bordered column or slot tags in the top trailing corner, and under them the
/// red price tag against the edge. In a cellar without slots the price takes the corner.
/// No quantity is drawn, only spoken.
struct CaveRailCard: View {
    let item: CaveCuveeCard.Item
    /// The bottle tapped on this row (the row's first bottle for this wine).
    let bottleId: String
    /// Column runs ("01", "05", "01–03") on a single-row rail, or full runs ("C08–10")
    /// on a multi-row block or cellar rail.
    let positions: [String]
    /// How many bottles stand there, spoken for a cellar without slots; nil on a grid.
    var count: Int? = nil
    /// They stand in a wine case, beside the slots: the count takes the tags' corner.
    var isCase = false
    /// Unique identifier suffix for this row, since one wine can appear on several rows.
    let rowId: String
    var onOpen: (String) -> Void = { _ in }
    var onTakeOut: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                VStack(alignment: .trailing, spacing: 5) {
                    if isCase, let count {
                        CaseLabel(text: "\(count) bouteilles").padding(.trailing, 9)
                    } else if !positions.isEmpty {
                        tags
                            .id(positions)
                            .transition(.cellarUpdate(reduceMotion: reduceMotion))
                            .frame(maxWidth: Self.width * 0.60, alignment: .trailing)
                            .padding(.trailing, 9)
                    }
                    if let price = item.price {
                        PriceTag(content: .price(price), compact: true)
                    }
                }
                .padding(.top, 9)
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

    /// The backdrop and the tilted bottle, flattened into one cached bitmap: drawn
    /// live, each card cost a blurred shadow, a gradient mask and two elliptical
    /// gradients composited on every frame, and a cave of rails scrolled at 20 fps.
    @ViewBuilder
    private var art: some View {
        // ImageRenderer takes a synchronous snapshot. Resolve the label in
        // the live view first so a new crop also updates the flattened card.
        if item.style.scan?.wineID != nil {
            HybridBottleStyle(style: item.style) { style in
                artContent(style: style)
            }
        } else {
            artContent(style: item.style)
        }
    }

    @ViewBuilder
    private func artContent(style: BottleArtwork.Style) -> some View {
        if !typeSize.isAccessibilitySize,
           let image = Self.cachedArt(item.artwork, style: style, colorScheme: colorScheme, displayScale: displayScale) {
            Image(uiImage: image)
                .resizable()
                .frame(width: Self.width, height: Self.height)
        } else {
            Self.liveArt(item.artwork, style: style)
        }
    }

    private static func liveArt(
        _ artwork: HomeWineList.Item, style: BottleArtwork.Style, rasterizeBottle: Bool = true
    ) -> some View {
        ZStack {
            HomeWineBackdrop(tint: artwork.tint, square: true)
            illustration(artwork, style: style, rasterizeBottle: rasterizeBottle)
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
        // Strip wineID and draw the bottle directly into Canvas so the outer
        // ImageRenderer never triggers a nested ImageRenderer or a duplicate bottle bitmap.
        var renderStyle = style
        renderStyle.scan?.wineID = nil
        let renderer = ImageRenderer(
            content: liveArt(artwork, style: renderStyle, rasterizeBottle: false)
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

    /// Flattens the upcoming cards of a cave at most one per display frame so neither
    /// the first scroll nor a swipe along a row stops to draw them, without starving
    /// scroll gestures on `@MainActor`.
    @MainActor
    static func prewarm(
        _ cards: [CaveCuveeCard.Item],
        colorScheme: ColorScheme,
        displayScale: CGFloat,
        skipScanned: Bool = false,
        limit: Int = 36
    ) async {
        let scale = max(1, Int(displayScale.rounded()))
        let dark = colorScheme == .dark
        var rendered = 0
        for card in cards.prefix(limit) {
            if Task.isCancelled { return }
            if skipScanned, card.style.scan?.wineID != nil { continue }
            let key = ArtKeyBox(ArtKey(
                style: card.style.bitmapKey, producer: card.artwork.producer, name: card.artwork.name,
                vintage: card.artwork.vintage, appellation: card.artwork.appellation,
                tint: String(describing: card.artwork.tint), dark: dark, scale: scale
            ))
            if artCache.object(forKey: key) != nil { continue }
            _ = cachedArt(card.artwork, style: card.style, colorScheme: colorScheme, displayScale: displayScale)
            rendered += 1
            // Yield a real frame (~20 ms) rather than `Task.yield()`, which immediately
            // re-enters `@MainActor` and monopolizes the main thread across dozens of cards.
            try? await Task.sleep(for: .milliseconds(20))
        }
        _ = rendered
    }

    private static func illustration(
        _ item: HomeWineList.Item, style: BottleArtwork.Style, rasterizeBottle: Bool = true
    ) -> some View {
        GeometryReader { geometry in
            let size = geometry.size
            let height = bottleHeight
            let scale = height / 300
            let label = style.labelCenter
            BottleArtwork(
                style: style, producer: item.producer, name: item.name,
                vintage: item.vintage, appellation: item.appellation,
                height: height, legible: true, rasterize: rasterizeBottle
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
        // Large text wraps upwards: it stops under the tags.
        .padding(.top, typeSize.isAccessibilitySize ? 68 : 0)
    }

    @ViewBuilder
    private var tags: some View {
        let tint = Color(light: 0x68182F, dark: 0xFFFFFF)
        let fill = colorScheme == .dark ? Color.black.opacity(0.32) : Color.white.opacity(0.34)
        if positions.count == 1, let only = positions.first {
            // Skip `ViewThatFits` multi-pass layout in the common single-tag case.
            HomeWinePosition(position: .slot(only), compact: true, dense: true)
                .background(fill, in: .rect(cornerRadius: 4))
                .foregroundStyle(tint)
        } else {
            let shown = min(2, positions.count)
            ViewThatFits(in: .horizontal) {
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
    }

    private var accessibilityText: String {
        let slotText = positions.joined(separator: ", ")
        return [
            item.title, item.isFavorite ? String(localized: "Favori") : nil, item.subtitle,
            slotText.isEmpty ? nil : slotText, item.price,
            count.flatMap { $0 > 1 ? String(localized: "\($0) bouteilles en cave") : nil },
        ]
            .compactMap(\.self)
            .joined(separator: ", ")
    }
}

/// The row index tab perched on the leading edge of a rail (variant B): flush with
/// the screen's left border, rounded on the right, and echoing the bordered column tags.
/// Flattened once per label/appearance so scrolling rails never pay a live `.shadow`
/// offscreen pass per row.
struct CaveRowTab: View {
    let label: String

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    private static let shadowPadLeading: CGFloat = 0
    private static let shadowPadTop: CGFloat = 3
    private static let shadowPadTrailing: CGFloat = 5
    private static let shadowPadBottom: CGFloat = 6

    var body: some View {
        Group {
            if let image = Self.cachedImage(label: label, colorScheme: colorScheme, displayScale: displayScale) {
                Image(uiImage: image)
                    .padding(.top, -Self.shadowPadTop)
            } else {
                Self.liveTab(label: label, colorScheme: colorScheme)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func liveTab(label: String, colorScheme: ColorScheme) -> some View {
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
            .background(Color(.systemBackground).opacity(colorScheme == .dark ? 0.90 : 0.94), in: shape)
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
        let dark: Bool
        let scale: Int
    }

    @MainActor private static var imageCache: [CacheKey: UIImage] = [:]

    @MainActor
    private static func cachedImage(label: String, colorScheme: ColorScheme, displayScale: CGFloat) -> UIImage? {
        let scale = max(1, Int(displayScale.rounded()))
        let key = CacheKey(label: label, dark: colorScheme == .dark, scale: scale)
        if let hit = imageCache[key] { return hit }
        let renderer = ImageRenderer(
            content: liveTab(label: label, colorScheme: colorScheme)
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
        CaveRailCard(item: item, bottleId: item.wineId, positions: [], count: 6, isCase: true, rowId: "case")
            .padding(.leading, 14)
    }
    .padding(.vertical, 24)
}
