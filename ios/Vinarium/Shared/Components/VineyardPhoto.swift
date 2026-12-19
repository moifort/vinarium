import SwiftUI
import UIKit

extension VineyardAtlas {
    /// The catalogue shipped in the app, read once on first use.
    static let shipped: VineyardAtlas? = {
        guard let url = Bundle.main.url(forResource: "landscapes", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? VineyardAtlas(data: data)
    }()

    /// Wine uses its origin. Other drinks use the same style key as the bottle.
    static func photo(
        beverageType: BeverageType, subtype: BeverageSubtype? = nil,
        country: String?, appellation: String?, region: String?
    ) -> BeverageArtwork.Landscape? {
        if beverageType == .wine {
            return shipped?.landscape(country: country, appellation: appellation, region: region).photo
        }
        let key = BeverageArtwork.key(for: beverageType, subtype: subtype)
        return BeverageArtwork.shipped?.landscapes[key]
    }
}

extension VineyardAtlas.Entry {
    var photo: BeverageArtwork.Landscape { .init(file: file, sky: sky, ground: ground) }
}

extension BeverageArtwork.Landscape {
    var skyColor: Color { Color(artworkHex: sky) }
    var groundColor: Color { Color(artworkHex: ground) }
}

/// The decoded photographs, a few at a time: the one on screen and its neighbours in
/// the home's carousel. Decoded off the main thread; the system empties the cache
/// under memory pressure, and the pictures are read again from the app when needed.
final class VineyardPhotoLibrary: @unchecked Sendable {
    static let shared = VineyardPhotoLibrary()

    private let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 8
        // Eight 1206 px squares at four bytes a pixel; iOS evicts automatically on pressure.
        cache.totalCostLimit = 8 * 1206 * 1206 * 4
        return cache
    }()

    func cached(_ entry: BeverageArtwork.Landscape) -> UIImage? {
        cache.object(forKey: entry.file as NSString)
    }

    func image(for entry: BeverageArtwork.Landscape) async -> UIImage? {
        if let hit = cached(entry) { return hit }
        let file = entry.file
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let url = Bundle.main.url(forResource: file, withExtension: nil),
                  let image = UIImage(contentsOfFile: url.path)
            else { return nil }
            return await image.byPreparingForDisplay() ?? image
        }.value
        guard let image else { return nil }
        let cost = Int(image.size.width * image.scale * image.size.height * image.scale * 4)
        cache.setObject(image, forKey: file as NSString, cost: cost)
        return image
    }
}

/// A wine's vineyard as a photograph, the same picture on the home and on the wine's
/// sheet. On the home it rises out of the sky behind the figures, fades into its own
/// ground under the buttons and, in the dark, sinks into a dusk that keeps the white
/// words readable. On the sheet it fills the top of the page. Either way its lower
/// corners carry a light blur, as if seen through the nearest leaves. Before the picture is
/// decoded, its sky and its ground already stand in its place.
struct VineyardPhoto: View {
    /// What to draw; nil while the wine's origin is not known yet: the sky alone.
    let entry: BeverageArtwork.Landscape?
    var layout: Layout = .home(.wine, nil)

    enum Layout { case home(BeverageType, BeverageSubtype?), sheet }

    @Environment(\.colorScheme) private var colorScheme
    @State private var image: (file: String, bitmap: UIImage)?

    /// Where the picture starts below the top of the home, and how tall it is drawn.
    static let homeTop: CGFloat = 117
    static let homeHeight: CGFloat = 412
    /// The dusk laid over the home's sky in the dark.
    static let dusk = Color(hex: 0x10172D)

    /// How far the home's sky runs on above its top, its haze and its dusk carried on
    /// along their own slope: the room the page leaves the bar when scrolled back to the
    /// very top, so the sky darkens or lightens right up to the screen's edge.
    static let homeLead: CGFloat = 64

    /// The veil of light over the top of the home's sky, and how far down it fades out.
    private static let hazeTop = 0.33
    private static let hazeDepth: CGFloat = 190
    /// The dusk's opacity at the top of the home, and how much it loses down its first
    /// stretch.
    private static let duskTop = 0.91
    private static let duskFall = 0.12
    private static let duskFallDepth: CGFloat = 131

    /// The haze and the dusk at the very top of the lead, carried on along their slope.
    private static let hazeLead = hazeTop * (1 + homeLead / hazeDepth)
    private static let duskLead = min(1, duskTop + duskFall * homeLead / duskFallDepth)

    /// The colour the home's sky has at the top of its lead: what carries the sky on
    /// above it, for a pull past the top, so the two meet without a seam.
    static func skyAbove(_ entry: BeverageArtwork.Landscape, dark: Bool) -> some View {
        entry.skyColor
            .overlay { Color.white.opacity(hazeLead) }
            .overlay { if dark { dusk.opacity(duskLead) } }
    }

    private var dark: Bool { colorScheme == .dark }
    private var sky: Color { entry?.skyColor ?? Color(hex: 0xA3C2E5) }
    private var ground: Color { entry?.groundColor ?? Color(hex: 0x22220B) }
    private var shown: UIImage? {
        guard let entry else { return nil }
        if let image, image.file == entry.file { return image.bitmap }
        return VineyardPhotoLibrary.shared.cached(entry)
    }

    var body: some View {
        GeometryReader { proxy in
            switch layout {
            case let .home(type, subtype): home(proxy.size, type: type, subtype: subtype)
            case .sheet: sheet(proxy.size)
            }
        }
        .task(id: entry?.file) {
            guard let entry else { image = nil; return }
            let loaded = await VineyardPhotoLibrary.shared.image(for: entry)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                image = loaded.map { (entry.file, $0) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Home

    /// The home's layers, the sky's lead on top: every place is given in points from the
    /// top of the home, below the lead.
    private func home(_ size: CGSize, type: BeverageType, subtype: BeverageSubtype?) -> some View {
        // Keep the mill, cliffs, abbey or hops visible beside the bottle on the right.
        let mirror = type == .beer && [.blonde, .stout, .triple, .other].contains(subtype ?? .other)
        let lead = Self.homeLead
        let height = size.height
        let rest = height - lead
        let box = CGSize(width: size.width + 10, height: Self.homeHeight)
        /// A place on the home, in points from its top, as a fraction of the whole view.
        func at(_ point: CGFloat) -> CGFloat { (lead + point) / height }
        func of(_ fraction: CGFloat) -> CGFloat { at(fraction * rest) }
        return ZStack(alignment: .topLeading) {
            LinearGradient(stops: [
                .init(color: sky, location: 0), .init(color: sky, location: of(0.5)), .init(color: ground, location: of(0.85)),
            ], startPoint: .top, endPoint: .bottom)
            LinearGradient(stops: [
                .init(color: .white.opacity(Self.hazeLead), location: 0),
                .init(color: .white.opacity(0), location: at(Self.hazeDepth)),
            ], startPoint: .top, endPoint: .bottom)
            if let shown {
                picture(shown, box)
                    .scaleEffect(x: mirror ? -1 : 1, y: 1)
                    .mask(LinearGradient(stops: [
                        .init(color: .clear, location: 0), .init(color: .black, location: 0.21),
                    ], startPoint: .top, endPoint: .bottom))
                    .offset(x: -5, y: lead + Self.homeTop)
                    .transition(.opacity)
            }
            LinearGradient(stops: [
                .init(color: ground.opacity(0), location: of(0.62)), .init(color: ground, location: of(0.91)),
            ], startPoint: .top, endPoint: .bottom)
            if dark {
                LinearGradient(stops: [
                    .init(color: Self.dusk.opacity(Self.duskLead), location: 0),
                    .init(color: Color(hex: 0x1B203A).opacity(Self.duskTop - Self.duskFall), location: at(Self.duskFallDepth)),
                    .init(color: Color(hex: 0x291D37).opacity(0.62), location: of(0.46)),
                    .init(color: Color(hex: 0x432429).opacity(0.13), location: of(0.65)),
                    .init(color: Color(hex: 0x432429).opacity(0), location: of(0.8)),
                ], startPoint: .top, endPoint: .bottom)
            } else if type != .wine {
                // A light haze behind the name keeps dark lettering legible on foliage.
                EllipticalGradient(
                    stops: [
                        .init(color: Color(hex: 0xEDF6FF).opacity(0.93), location: 0),
                        .init(color: Color(hex: 0xEDF6FF).opacity(0.67), location: 0.43),
                        .init(color: .clear, location: 0.9),
                    ],
                    center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
                )
                .frame(width: size.width * 1.5, height: rest * 0.6)
                .position(x: size.width * 0.15, y: lead + rest * 0.4)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    // MARK: - Sheet

    private func sheet(_ size: CGSize) -> some View {
        let box = CGSize(width: size.width + 10, height: size.height + 10)
        let shade = Color(hex: 0x160F19)
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [sky, ground], startPoint: .top, endPoint: .bottom)
            if let shown {
                picture(shown, box)
                    .offset(x: -5, y: -5)
                    .transition(.opacity)
            }
            LinearGradient(stops: dark ? [
                .init(color: Self.dusk.opacity(0.58), location: 0),
                .init(color: shade.opacity(0), location: 0.57),
                .init(color: shade.opacity(0.4), location: 0.91),
            ] : [
                .init(color: shade.opacity(0), location: 0.67),
                .init(color: shade.opacity(0.3), location: 0.91),
            ], startPoint: .top, endPoint: .bottom)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    // MARK: - Picture

    /// The photograph filling its box, then a blurred copy of it over its two lower
    /// corners.
    private func picture(_ image: UIImage, _ box: CGSize) -> some View {
        let photo = Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: box.width, height: box.height)
            .clipped()
        return photo.overlay {
            photo
                .blur(radius: 1.45)
                .opacity(0.83)
                .mask { Self.leaves(box) }
        }
    }

    /// Two soft ellipses at the lower corners, where the nearest leaves would be.
    private static func leaves(_ box: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            ellipse(rx: box.width * 0.32, ry: box.height * 0.38)
                .position(x: 0, y: box.height * 0.97)
            ellipse(rx: box.width * 0.35, ry: box.height * 0.36)
                .position(x: box.width, y: box.height * 0.97)
        }
        .frame(width: box.width, height: box.height)
    }

    private static func ellipse(rx: CGFloat, ry: CGFloat) -> some View {
        EllipticalGradient(
            stops: [.init(color: .black, location: 0.38), .init(color: .clear, location: 0.93)],
            center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
        )
        .frame(width: rx * 2, height: ry * 2)
    }
}

#Preview("Accueil") {
    VineyardPhoto(entry: VineyardAtlas.shipped?.entries.first { $0.id == "fr-bandol" }?.photo)
        .frame(height: FeaturedWineCarousel.sectionHeight + VineyardPhoto.homeLead)
        .ignoresSafeArea()
}

#Preview("Fiche") {
    VineyardPhoto(entry: VineyardAtlas.shipped?.entries.first { $0.id == "fr-medoc" }?.photo, layout: .sheet)
        .frame(height: 419)
}
