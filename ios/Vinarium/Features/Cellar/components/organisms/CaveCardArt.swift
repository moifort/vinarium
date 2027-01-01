import SwiftUI

/// The top of a cave card: the bottle framed close on its label, tilted, over the wine's
/// ground. Shared by the rails, the wines a search finds, the unfolded reserve and the
/// thumbnails of a move.
struct CaveCardArt: View {
    let artwork: HomeWineList.Item
    let style: BottleArtwork.Style
    let size: CGSize
    var framing = Framing.card

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.displayScale) private var displayScale

    /// How the bottle stands in its card.
    enum Framing: Hashable {
        /// Leaning to the right on the left of the card, fading out above the caption.
        case card
        /// Leaning to the left, whole down to the edge: the slot's tag has the top right corner.
        case thumbnail
        /// Leaning to the right, whole, the label in the middle of a list's row.
        case row(bottle: CGFloat)

        /// The bottle's drawn height, cropped by the card to its label.
        func bottleHeight(in size: CGSize) -> CGFloat {
            switch self {
            case .card: 204
            case .thumbnail: min(size.height * 2.2, size.width * 3.1)
            case let .row(bottle): bottle
            }
        }

        /// Where the middle of the label lands.
        func labelCenter(in size: CGSize) -> CGPoint {
            switch self {
            case .card: CGPoint(x: min(size.width * 0.23, 42), y: size.height * 0.40)
            case .thumbnail: CGPoint(x: size.width * 0.45, y: size.height * 0.72)
            case .row: CGPoint(x: size.width / 2, y: size.height * 0.54)
            }
        }

        var lean: Angle {
            switch self {
            case .card, .row: .degrees(12)
            case .thumbnail: .degrees(-20)
            }
        }
    }

    @State private var flattened: UIImage?

    /// The backdrop and the tilted bottle, flattened into one cached bitmap: drawn
    /// live, each card cost a blurred shadow, a gradient mask and two elliptical
    /// gradients composited on every frame, and a cave of rails scrolled at 20 fps.
    @ViewBuilder
    var body: some View {
        if typeSize.isAccessibilitySize {
            Self.art(artwork, style: style, framing: framing)
        } else {
            let card = Card(
                artwork, style: style, size: size, framing: framing, colorScheme: colorScheme, displayScale: displayScale
            )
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

    private static func art(
        _ artwork: HomeWineList.Item, style: BottleArtwork.Style, framing: Framing, developed: UIImage? = nil
    ) -> some View {
        ZStack {
            HomeWineBackdrop(tint: artwork.tint, square: true)
            illustration(artwork, style: style, framing: framing, developed: developed)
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
        let framing: Framing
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
        let framing: Framing
        let colorScheme: ColorScheme
        let key: ArtKey

        init(
            _ artwork: HomeWineList.Item, style: BottleArtwork.Style, size: CGSize, framing: Framing,
            colorScheme: ColorScheme, displayScale: CGFloat
        ) {
            self.artwork = artwork
            self.style = style
            self.size = size
            self.framing = framing
            self.colorScheme = colorScheme
            key = ArtKey(
                style: style, producer: artwork.producer, name: artwork.name,
                vintage: artwork.vintage, appellation: artwork.appellation,
                tint: String(describing: artwork.tint), width: Int(size.width), height: Int(size.height),
                framing: framing, dark: colorScheme == .dark, scale: max(1, Int(displayScale.rounded()))
            )
        }
    }

    /// Develops the bottle away from the main thread, then flattens the card with it. The
    /// bottle's own picture is not kept: the card is, on disk too, so a card asked for twice at once, by
    /// the screen and by `prewarm`, is made once.
    @MainActor
    private static func flatten(_ card: Card) async -> UIImage? {
        let key = ArtKeyBox(card.key)
        if let hit = artCache.object(forKey: key) { return hit }
        let account = BottlePrints.account
        let cost = Int(card.size.width * card.size.height) * card.key.scale * card.key.scale * 4
        if let print = await BottlePrints.find(card.key, scale: CGFloat(card.key.scale)) {
            if account == BottlePrints.account { artCache.setObject(print, forKey: key, cost: cost) }
            return print
        }
        let artwork = card.artwork, scale = CGFloat(card.key.scale)
        let order = BottleOrder(
            style: card.style,
            text: .init(
                producer: artwork.producer, name: artwork.name, vintage: artwork.vintage,
                appellation: artwork.appellation, classification: nil, kind: card.style.kind
            ),
            legible: true, height: card.framing.bottleHeight(in: card.size), displayScale: scale
        )
        let bottle = await BottleDarkroom.develop(order, keep: false) { artCache.object(forKey: key) != nil }
        if let made = artCache.object(forKey: key) { return made }
        guard let bottle, !Task.isCancelled else { return nil }
        let renderer = ImageRenderer(
            content: art(artwork, style: card.style, framing: card.framing, developed: bottle)
                .frame(width: card.size.width, height: card.size.height)
                .clipped()
                .environment(\.colorScheme, card.colorScheme)
                .environment(\.displayScale, scale)
        )
        renderer.scale = scale
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return nil }
        guard account == BottlePrints.account else { return image }
        artCache.setObject(image, forKey: key, cost: cost)
        BottlePrints.keep(image, for: card.key, account: account)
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
        size: CGSize = CGSize(width: CaveRailCard.width, height: CaveRailCard.height),
        limit: Int = 36
    ) async {
        for item in cards.prefix(limit) {
            if Task.isCancelled { return }
            let card = Card(
                item.artwork, style: item.style, size: size, framing: .card, colorScheme: colorScheme, displayScale: displayScale
            )
            if artCache.object(forKey: ArtKeyBox(card.key)) != nil { continue }
            _ = await flatten(card)
            // Yield a real frame (~20 ms) rather than `Task.yield()`, which immediately
            // re-enters `@MainActor` and monopolizes the main thread across dozens of cards.
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    private static func illustration(
        _ item: HomeWineList.Item, style: BottleArtwork.Style, framing: Framing, developed: UIImage?
    ) -> some View {
        GeometryReader { geometry in
            let height = framing.bottleHeight(in: geometry.size)
            let center = framing.labelCenter(in: geometry.size)
            let scale = height / 300
            let label = style.labelCenter
            BottleArtwork(
                style: style, producer: item.producer, name: item.name,
                vintage: item.vintage, appellation: item.appellation,
                height: height, legible: true, developed: developed
            )
            .rotationEffect(
                framing.lean,
                anchor: UnitPoint(x: label.x / style.canvasWidth, y: label.y / 300)
            )
            .position(
                x: center.x + style.canvasWidth * scale / 2 - label.x * scale,
                y: center.y + height / 2 - label.y * scale
            )
            .mask {
                if framing == .card {
                    LinearGradient(
                        stops: [.init(color: .black, location: 0.44), .init(color: .clear, location: 0.74)],
                        startPoint: .top, endPoint: .bottom
                    )
                } else {
                    Rectangle()
                }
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
        CaveCardArt(artwork: item.artwork, style: item.style, size: CGSize(width: 56, height: 72), framing: .thumbnail)
    }
}
