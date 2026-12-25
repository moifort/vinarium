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

    @State private var flattened: UIImage?

    /// The backdrop and the tilted bottle, flattened into one cached bitmap: drawn
    /// live, each card cost a blurred shadow, a gradient mask and two elliptical
    /// gradients composited on every frame, and a cave of rails scrolled at 20 fps.
    @ViewBuilder
    var body: some View {
        // Resolve the label in the live view first, so a new crop also updates the
        // flattened card.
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
        if typeSize.isAccessibilitySize {
            Self.art(artwork, style: style)
        } else {
            let card = Card(artwork, style: style, size: size, colorScheme: colorScheme, displayScale: displayScale)
            ZStack {
                if let image = Self.artCache.object(forKey: ArtKeyBox(card.key)) ?? flattened {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: size.width, height: size.height)
                } else {
                    HomeWineBackdrop(tint: artwork.tint, square: true)
                }
            }
            .task(id: card.key) {
                let isNew = flattened == nil && Self.artCache.object(forKey: ArtKeyBox(card.key)) == nil
                // A card that changes keeps its last picture until the new one is ready, never
                // past a failure: it would show another wine.
                let image = await Self.flatten(card)
                guard !Task.isCancelled else { return }
                withAnimation(isNew ? .easeOut(duration: 0.2) : nil) { flattened = image }
            }
        }
    }

    private static func art(_ artwork: HomeWineList.Item, style: BottleArtwork.Style, developed: UIImage? = nil) -> some View {
        ZStack {
            HomeWineBackdrop(tint: artwork.tint, square: true)
            illustration(artwork, style: style, developed: developed)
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

    /// The labels belong to the account that leaves.
    @MainActor static func clearCache() { artCache.removeAllObjects() }

    /// A card at the size and in the appearance it shows in.
    private struct Card {
        let artwork: HomeWineList.Item
        let style: BottleArtwork.Style
        let size: CGSize
        let colorScheme: ColorScheme
        let key: ArtKey

        init(_ artwork: HomeWineList.Item, style: BottleArtwork.Style, size: CGSize, colorScheme: ColorScheme, displayScale: CGFloat) {
            self.artwork = artwork
            // The label's crop is already looked up: nothing in the flattened card does it again.
            var resolved = style
            resolved.scan?.wineID = nil
            self.style = resolved
            self.size = size
            self.colorScheme = colorScheme
            key = ArtKey(
                style: style.bitmapKey, producer: artwork.producer, name: artwork.name,
                vintage: artwork.vintage, appellation: artwork.appellation,
                tint: String(describing: artwork.tint), width: Int(size.width), height: Int(size.height),
                dark: colorScheme == .dark, scale: max(1, Int(displayScale.rounded()))
            )
        }
    }

    /// Develops the bottle away from the main thread, then flattens the card with it. The
    /// bottle's own picture is not kept: the card is, so a card asked for twice at once, by
    /// the screen and by `prewarm`, is made once.
    @MainActor
    private static func flatten(_ card: Card) async -> UIImage? {
        let key = ArtKeyBox(card.key)
        if let hit = artCache.object(forKey: key) { return hit }
        let artwork = card.artwork, scale = CGFloat(card.key.scale)
        let order = BottleOrder(
            style: card.style,
            text: .init(
                producer: artwork.producer, name: artwork.name, vintage: artwork.vintage,
                appellation: artwork.appellation, classification: nil, kind: card.style.kind
            ),
            legible: true, height: bottleHeight, displayScale: scale
        )
        let bottle = await BottleDarkroom.develop(order, keep: false) { artCache.object(forKey: key) != nil }
        if let made = artCache.object(forKey: key) { return made }
        guard let bottle, !Task.isCancelled else { return nil }
        let renderer = ImageRenderer(
            content: art(artwork, style: card.style, developed: bottle)
                .frame(width: card.size.width, height: card.size.height)
                .clipped()
                .environment(\.colorScheme, card.colorScheme)
                .environment(\.displayScale, scale)
        )
        renderer.scale = scale
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return nil }
        artCache.setObject(image, forKey: key, cost: Int(card.size.width * card.size.height * scale * scale) * 4)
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
        for item in cards.prefix(limit) {
            if Task.isCancelled { return }
            if skipScanned, item.style.scan?.wineID != nil { continue }
            let card = Card(item.artwork, style: item.style, size: size, colorScheme: colorScheme, displayScale: displayScale)
            if artCache.object(forKey: ArtKeyBox(card.key)) != nil { continue }
            _ = await flatten(card)
            // Yield a real frame (~20 ms) rather than `Task.yield()`, which immediately
            // re-enters `@MainActor` and monopolizes the main thread across dozens of cards.
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    private static func illustration(
        _ item: HomeWineList.Item, style: BottleArtwork.Style, developed: UIImage?
    ) -> some View {
        GeometryReader { geometry in
            let size = geometry.size
            let height = bottleHeight
            let scale = height / 300
            let label = style.labelCenter
            BottleArtwork(
                style: style, producer: item.producer, name: item.name,
                vintage: item.vintage, appellation: item.appellation,
                height: height, legible: true, developed: developed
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
