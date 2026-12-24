import SwiftUI

/// The top of a cave card: the bottle framed close on its label, tilted, over the wine's
/// ground. Shared by the rails, the wines a search finds and the unfolded reserve.
struct CaveCardArt: View {
    let artwork: HomeWineList.Item
    let style: BottleArtwork.Style
    let size: CGSize

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.displayScale) private var displayScale

    /// The bottle's drawn height, cropped by the card to its label.
    private static let bottleHeight: CGFloat = 204

    /// The backdrop and the tilted bottle, flattened into one cached bitmap: drawn
    /// live, each card cost a blurred shadow, a gradient mask and two elliptical
    /// gradients composited on every frame, and a cave of rails scrolled at 20 fps.
    @ViewBuilder
    var body: some View {
        // ImageRenderer takes a synchronous snapshot. Resolve the label in
        // the live view first so a new crop also updates the flattened card.
        if style.scan?.wineID != nil {
            HybridBottleStyle(style: style) { style in
                artContent(style: style)
            }
        } else {
            artContent(style: style)
        }
    }

    @ViewBuilder
    private func artContent(style: BottleArtwork.Style) -> some View {
        if !typeSize.isAccessibilitySize,
           let image = Self.cachedArt(artwork, style: style, size: size, colorScheme: colorScheme, displayScale: displayScale) {
            Image(uiImage: image)
                .resizable()
                .frame(width: size.width, height: size.height)
        } else {
            Self.liveArt(artwork, style: style)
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
        let width: Int
        let height: Int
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
        _ artwork: HomeWineList.Item, style: BottleArtwork.Style, size: CGSize,
        colorScheme: ColorScheme, displayScale: CGFloat
    ) -> UIImage? {
        let scale = max(1, Int(displayScale.rounded()))
        let key = ArtKeyBox(ArtKey(
            style: style.bitmapKey, producer: artwork.producer, name: artwork.name,
            vintage: artwork.vintage, appellation: artwork.appellation,
            tint: String(describing: artwork.tint), width: Int(size.width), height: Int(size.height),
            dark: colorScheme == .dark, scale: scale
        ))
        if let hit = artCache.object(forKey: key) { return hit }
        // Strip wineID and draw the bottle directly into Canvas so the outer
        // ImageRenderer never triggers a nested ImageRenderer or a duplicate bottle bitmap.
        var renderStyle = style
        renderStyle.scan?.wineID = nil
        let renderer = ImageRenderer(
            content: liveArt(artwork, style: renderStyle, rasterizeBottle: false)
                .frame(width: size.width, height: size.height)
                .clipped()
                .environment(\.colorScheme, colorScheme)
                .environment(\.displayScale, CGFloat(scale))
        )
        renderer.scale = CGFloat(scale)
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return nil }
        artCache.setObject(image, forKey: key, cost: Int(size.width * size.height) * scale * scale * 4)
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
        size: CGSize = CGSize(width: CaveRailCard.width, height: CaveRailCard.height),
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
                tint: String(describing: card.artwork.tint), width: Int(size.width), height: Int(size.height),
                dark: dark, scale: scale
            ))
            if artCache.object(forKey: key) != nil { continue }
            _ = cachedArt(card.artwork, style: card.style, size: size, colorScheme: colorScheme, displayScale: displayScale)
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
                x: min(size.width * 0.23, 42) + style.canvasWidth * scale / 2 - label.x * scale,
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
}

#Preview {
    let item = CaveCuveeCard.Item.previews[0]
    VStack {
        CaveCardArt(artwork: item.artwork, style: item.style, size: CGSize(width: 166, height: 110))
        CaveCardArt(artwork: item.artwork, style: item.style, size: CGSize(width: 353, height: 114))
    }
}
