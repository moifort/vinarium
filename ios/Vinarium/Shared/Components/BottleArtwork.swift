import SwiftUI
import UIKit

/// A whole bottle drawn with its label written on it, in the house style of the
/// wine's family (see `BottleLabel.swift`): a framed château label on a Bordeaux
/// bottle, a domaine label on a Burgundy one, a shield on a Champagne, a veil on a
/// Provence flute. Scans use the observed label and bottle. Unscanned beers
/// and spirits use the shipped templates for their subtype; ciders, sakes and
/// other drinks a bottle of their own (`LabelTraits.drawn`).
/// Drawn in a 300-unit-tall space scaled to `height`, then cached as a rasterized image so
/// scrolling, tab switching and pushing detail pages never redraw the glass
/// slices, five blur filters or custom-font label layout.
struct BottleArtwork: View {
    let style: Style
    let producer: String?
    let name: String
    let vintage: Int?
    var appellation: String? = nil
    var classification: String? = nil
    let height: CGFloat
    /// The label set large enough to read on a home vignette, where the bottle is
    /// cropped to its label; a whole bottle keeps the finer one, its name beside it.
    var legible = false
    /// When already inside an outer `ImageRenderer` (such as a flattened rail card),
    /// draw directly into `Canvas` instead of running a nested `ImageRenderer` and
    /// caching a second bitmap.
    var rasterize = true

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        if style.scan?.wineID != nil {
            HybridBottleStyle(style: style) { resolved in
                artwork(resolved)
            }
        } else {
            artwork(style)
        }
    }

    private func artwork(_ style: Style) -> some View {
        let scale = height / 300
        let width = style.canvasWidth * scale
        let text = LabelText(
            producer: producer, name: name, vintage: vintage,
            appellation: appellation, classification: classification, kind: style.kind
        )
        return Group {
            if rasterize, let image = Self.cachedImage(
                style: style, text: text, height: height, legible: legible, displayScale: displayScale
            ) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: width, height: height)
            } else {
                Canvas { context, _ in
                    context.scaleBy(x: scale, y: scale)
                    Self.draw(style: style, text: text, legible: legible, in: &context)
                }
                .frame(width: width, height: height)
            }
        }
        // The glass sits on its background like an object, not a sticker.
        .shadow(color: .black.opacity(0.35), radius: 4 * max(scale, 0.5), y: 4 * max(scale, 0.5))
        .accessibilityHidden(true)
    }

    // MARK: - Raster cache

    private final class CacheKey: NSObject {
        let style: Style
        let text: LabelText
        let heightTenths: Int
        let legible: Bool
        let scale: Int

        init(style: Style, text: LabelText, height: CGFloat, legible: Bool, displayScale: CGFloat) {
            self.style = style.bitmapKey
            self.text = text
            self.heightTenths = Int((height * 10).rounded())
            self.legible = legible
            self.scale = max(1, Int(displayScale.rounded()))
        }

        override var hash: Int {
            var hasher = Hasher()
            hasher.combine(style)
            hasher.combine(text)
            hasher.combine(heightTenths)
            hasher.combine(legible)
            hasher.combine(scale)
            return hasher.finalize()
        }

        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? CacheKey else { return false }
            return heightTenths == other.heightTenths
                && legible == other.legible
                && scale == other.scale
                && style == other.style
                && text == other.text
        }
    }

    @MainActor private static let imageCache: NSCache<CacheKey, UIImage> = {
        let cache = NSCache<CacheKey, UIImage>()
        // A whole cave of rail cards must fit: at 24 MB only about fifteen 300pt
        // bitmaps stayed, and every card scrolled into view rasterized again on the
        // main thread. NSCache still evicts under memory pressure.
        cache.countLimit = 300
        cache.totalCostLimit = 128 * 1024 * 1024
        return cache
    }()

    @MainActor
    private static func cachedImage(
        style: Style, text: LabelText, height: CGFloat, legible: Bool, displayScale: CGFloat
    ) -> UIImage? {
        guard height > 0 else { return nil }
        // Bucket standard display sizes so Home (240pt) and WineDetailPage (292pt)
        // share one rasterized 300pt bitmap instead of re-running ImageRenderer
        // synchronously on the main thread during the push transition.
        // Cave rail cards (204pt) get their own smaller bucket: half the pixels of a
        // 300pt bitmap, so twice as many fit in the cache.
        let renderHeight: CGFloat = if height <= 120 {
            120
        } else if height <= 210 {
            210
        } else if height <= 300 {
            300
        } else {
            height
        }
        let key = CacheKey(style: style, text: text, height: renderHeight, legible: legible, displayScale: displayScale)
        if let hit = imageCache.object(forKey: key) { return hit }
        let scale = renderHeight / 300
        let renderer = ImageRenderer(
            content: Canvas { context, _ in
                context.scaleBy(x: scale, y: scale)
                draw(style: style, text: text, legible: legible, in: &context)
            }
            .frame(width: style.canvasWidth * scale, height: renderHeight)
        )
        renderer.scale = displayScale
        guard let image = renderer.uiImage else { return nil }
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        imageCache.setObject(image, forKey: key, cost: cost)
        return image
    }

    private static func draw(style: Style, text: LabelText, legible: Bool, in context: inout GraphicsContext) {
        if let scan = style.scan {
            scan.draw(text: text, legible: legible, context: context)
            return
        }
        if let template = style.template {
            if let image = UIImage(named: template.file) {
                let canvas = CGRect(x: 0, y: 0, width: style.canvasWidth, height: 300)
                context.draw(Image(uiImage: image), in: canvas)
                let ink = Color(artworkHex: template.ink)
                let pen = LabelPen(context: context)
                pen.write(
                    text.name.uppercased(), .baskervilleBold, template.nameSize, ink,
                    x: canvas.midX, y: template.nameY + template.nameSize * 0.32, maxWidth: template.width
                )
                if let kind = text.kind {
                    pen.write(
                        kind.uppercased(), .baskervilleBold, template.kindSize, ink, tracking: 1.1,
                        x: canvas.midX, y: template.kindY + template.kindSize * 0.32, maxWidth: template.width
                    )
                }
                return
            }
            // A missing file still gets a centered, hand-drawn bottle.
            context.translateBy(x: (style.canvasWidth - 100) / 2, y: 0)
        }
        let shape = style.shape
        let outline = shape.profile.outline
        // The glass, shaded across its own width at every height (`BottleGlass`).
        BottleGlass.fill(style.glass.gradient, shape: shape, in: context)

        var inside = context
        inside.clip(to: outline)
        if style.glass.isClear {
            inside.fill(Path(CGRect(x: 0, y: 0, width: 100, height: 300)), with: .color(.white.opacity(0.18)))
        }
        // The capsule round the neck, with the shadow line at its lip.
        BottleGlass.fill(style.capsule.gradient, shape: shape, to: shape.capsuleHeight, in: inside)
        inside.fill(
            Path(CGRect(x: 0, y: shape.capsuleHeight - 3, width: 100, height: 3)),
            with: .color(.black.opacity(0.2))
        )
        // The paper label, in the family's style.
        if legible {
            BottleArtwork.drawLegibleLabel(style.look, text: text, in: shape.label, context: inside)
        } else {
            BottleArtwork.drawLabel(style.look, text: text, in: shape.label, context: inside)
        }
        // Light that follows the glass round the shoulder and down the neck.
        BottleGlass.light(shape: shape, clear: style.glass.isClear, in: context)
        drawLip(style: style, shape: shape, in: context)
    }

    /// The rim at the mouth, under the capsule: a hair wider than the neck and a few
    /// units high, so the top reads as glass finished by hand rather than cut flat.
    private static func drawLip(style: Style, shape: Shape, in context: GraphicsContext) {
        let (left, right) = shape.neck
        let lip = CGRect(x: left - 0.9, y: 7, width: right - left + 1.8, height: 5.5)
        let path = Path(roundedRect: lip, cornerRadius: 1.6)
        context.fill(path, with: .linearGradient(
            style.capsule.gradient,
            startPoint: CGPoint(x: lip.minX, y: 0),
            endPoint: CGPoint(x: lip.maxX, y: 0)
        ))
        context.stroke(
            Path { $0.move(to: CGPoint(x: lip.minX + 1, y: lip.minY + 1)); $0.addLine(to: CGPoint(x: lip.maxX - 1, y: lip.minY + 1)) },
            with: .color(.white.opacity(0.45)), lineWidth: 0.6
        )
        context.stroke(
            Path { $0.move(to: CGPoint(x: left, y: lip.maxY + 0.4)); $0.addLine(to: CGPoint(x: right, y: lip.maxY + 0.4)) },
            with: .color(.black.opacity(0.3)), lineWidth: 0.8
        )
    }
}

// MARK: - Style

extension BottleArtwork {
    struct Style: Hashable {
        let shape: Shape
        let glass: Glass
        let capsule: Capsule
        let look: LabelLook
        /// What a drink that is not wine is, written on its label.
        var kind: String? = nil
        var template: BeverageArtwork.Bottle? = nil

        var scan: ScannedBottle?

        /// Both raster caches retain only the crop fingerprint. The wine ID
        /// tells the loader where to look, but is not itself a drawing input.
        var bitmapKey: Style {
            var key = self
            key.scan?.wineID = nil
            key.scan?.labelPhoto = nil
            return key
        }

        var canvasWidth: CGFloat { scan?.geometry.width ?? (template == nil ? 100 : 160) }

        /// The middle of the label, in the drawing space: a home card frames the bottle on
        /// it, and each shape carries its paper at its own height (low on a Provence flute).
        var labelCenter: CGPoint {
            if let scan { return CGPoint(x: scan.label.midX, y: scan.label.midY) }
            guard let template else { return CGPoint(x: shape.label.midX, y: shape.label.midY) }
            return CGPoint(x: canvasWidth / 2, y: template.baseY * 0.62)
        }

        /// Width of the actual glass and position of its foot, excluding transparent
        /// margins. Used by the portrait tiles to keep the facts clear of the glass.
        var outline: CGRect {
            if let scan { return scan.geometry.bounds }
            guard let template else { return shape.path.boundingRect }
            return CGRect(
                x: (canvasWidth - template.glassWidth) / 2, y: 0,
                width: template.glassWidth, height: template.baseY
            )
        }

        /// Region and subtype supply a stable fallback, independently of the
        /// paper. A close-up of the label cannot change the shape of the glass.
        static func of(
            id: String,
            beverageType: BeverageType,
            subtype: BeverageSubtype?,
            color: WineColor?,
            family: LabelFamily? = nil,
            traits: LabelTraits? = nil,
            vintage: Int? = nil,
            year: Int = Calendar.current.component(.year, from: .now)
        ) -> Style {
            let pick = abs(id.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) })
            let family = family ?? .guess(beverageType: beverageType, subtype: subtype, color: color)
            let index = pick / 7
            let looks = LabelLook.looks(of: family)
            var look = looks[index % looks.count]
            let aged = vintage.map { $0 <= year - 25 } ?? false
            look.aged = aged && [.chateau, .burgundy, .south, .sweet, .italy, .rhone, .spain, .portugal].contains(family)
            let kind: String? = beverageType == .wine ? nil : beverageType.kindLabel(subtype)
            let (shape, glass): (Shape, Glass) = switch family {
            case .chateau: (.bordeaux, aged || pick % 4 == 0 ? .brown : .green)
            case .burgundy: (.burgundy, color == .white ? .olive : .green)
            case .champagne: (.champagne, .green)
            case .provence: (.provence, .pink)
            case .south: (.burgundy, .brown)
            case .alsace: (.flute, .green)
            case .sweet: (.bordeaux, .gold)
            case .natural: (.burgundy, .olive)
            case .italy: (.burgundy, .brown)
            case .spirit: (.whisky, .amber)
            case .loire: (.burgundy, color == .white ? .olive : .green)
            case .rhone: (.burgundy, .brown)
            case .spain: (.bordeaux, .brown)
            case .portugal: (.bordeaux, pick % 3 == 0 ? .green : .brown)
            case .germany: (.flute, pick % 2 == 0 ? .brown : .green)
            case .newWorld: (.bordeaux, color == .white ? .olive : .green)
            case .sparkling: (.champagne, .green)
            }
            var style = Style(shape: shape, glass: glass, capsule: look.capsule, look: look, kind: kind)
            if let traits = traits ?? .drawn(for: beverageType) {
                style.scan = ScannedBottle(
                    id: id, traits: traits, type: beverageType, subtype: subtype, color: color, family: family, fallback: style
                )
            } else if beverageType == .beer || beverageType == .spirit {
                let key = BeverageArtwork.key(for: beverageType, subtype: subtype)
                style.template = BeverageArtwork.shipped?.bottles[key]
            }
            return style
        }
    }

    enum Shape: Hashable {
        case bordeaux, burgundy, champagne, provence, flute, whisky

        var path: Path {
            switch self {
            case .bordeaux:
                Path { p in
                    p.move(to: CGPoint(x: 42, y: 8)); p.addLine(to: CGPoint(x: 58, y: 8)); p.addLine(to: CGPoint(x: 58, y: 92))
                    p.addCurve(to: CGPoint(x: 82, y: 128), control1: CGPoint(x: 58, y: 104), control2: CGPoint(x: 82, y: 108))
                    p.addLine(to: CGPoint(x: 82, y: 286)); p.addQuadCurve(to: CGPoint(x: 74, y: 294), control: CGPoint(x: 82, y: 294))
                    p.addLine(to: CGPoint(x: 26, y: 294)); p.addQuadCurve(to: CGPoint(x: 18, y: 286), control: CGPoint(x: 18, y: 294))
                    p.addLine(to: CGPoint(x: 18, y: 128))
                    p.addCurve(to: CGPoint(x: 42, y: 92), control1: CGPoint(x: 18, y: 108), control2: CGPoint(x: 42, y: 104))
                    p.closeSubpath()
                }
            case .burgundy:
                Path { p in
                    p.move(to: CGPoint(x: 43, y: 8)); p.addLine(to: CGPoint(x: 57, y: 8)); p.addLine(to: CGPoint(x: 57, y: 70))
                    p.addCurve(to: CGPoint(x: 84, y: 160), control1: CGPoint(x: 57, y: 110), control2: CGPoint(x: 84, y: 130))
                    p.addLine(to: CGPoint(x: 84, y: 286)); p.addQuadCurve(to: CGPoint(x: 76, y: 294), control: CGPoint(x: 84, y: 294))
                    p.addLine(to: CGPoint(x: 24, y: 294)); p.addQuadCurve(to: CGPoint(x: 16, y: 286), control: CGPoint(x: 16, y: 294))
                    p.addLine(to: CGPoint(x: 16, y: 160))
                    p.addCurve(to: CGPoint(x: 43, y: 70), control1: CGPoint(x: 16, y: 130), control2: CGPoint(x: 43, y: 110))
                    p.closeSubpath()
                }
            case .champagne:
                Path { p in
                    p.move(to: CGPoint(x: 40, y: 8)); p.addLine(to: CGPoint(x: 60, y: 8)); p.addLine(to: CGPoint(x: 60, y: 64))
                    p.addCurve(to: CGPoint(x: 86, y: 158), control1: CGPoint(x: 60, y: 108), control2: CGPoint(x: 86, y: 126))
                    p.addLine(to: CGPoint(x: 86, y: 284)); p.addQuadCurve(to: CGPoint(x: 76, y: 294), control: CGPoint(x: 86, y: 294))
                    p.addLine(to: CGPoint(x: 24, y: 294)); p.addQuadCurve(to: CGPoint(x: 14, y: 284), control: CGPoint(x: 14, y: 294))
                    p.addLine(to: CGPoint(x: 14, y: 158))
                    p.addCurve(to: CGPoint(x: 40, y: 64), control1: CGPoint(x: 14, y: 126), control2: CGPoint(x: 40, y: 108))
                    p.closeSubpath()
                }
            case .provence:
                // The waist sits above the label and the body runs straight under it,
                // so the paper is never cut by the glass.
                Path { p in
                    p.move(to: CGPoint(x: 43, y: 8)); p.addLine(to: CGPoint(x: 57, y: 8)); p.addLine(to: CGPoint(x: 57, y: 74))
                    p.addCurve(to: CGPoint(x: 79, y: 138), control1: CGPoint(x: 57, y: 94), control2: CGPoint(x: 79, y: 110))
                    p.addCurve(to: CGPoint(x: 73, y: 180), control1: CGPoint(x: 79, y: 160), control2: CGPoint(x: 73, y: 166))
                    p.addCurve(to: CGPoint(x: 82, y: 228), control1: CGPoint(x: 73, y: 196), control2: CGPoint(x: 82, y: 206))
                    p.addLine(to: CGPoint(x: 82, y: 282)); p.addQuadCurve(to: CGPoint(x: 70, y: 294), control: CGPoint(x: 82, y: 294))
                    p.addLine(to: CGPoint(x: 30, y: 294)); p.addQuadCurve(to: CGPoint(x: 18, y: 282), control: CGPoint(x: 18, y: 294))
                    p.addLine(to: CGPoint(x: 18, y: 228))
                    p.addCurve(to: CGPoint(x: 27, y: 180), control1: CGPoint(x: 18, y: 206), control2: CGPoint(x: 27, y: 196))
                    p.addCurve(to: CGPoint(x: 21, y: 138), control1: CGPoint(x: 27, y: 166), control2: CGPoint(x: 21, y: 160))
                    p.addCurve(to: CGPoint(x: 43, y: 74), control1: CGPoint(x: 21, y: 110), control2: CGPoint(x: 43, y: 94))
                    p.closeSubpath()
                }
            case .flute:
                Path { p in
                    p.move(to: CGPoint(x: 44, y: 8)); p.addLine(to: CGPoint(x: 56, y: 8)); p.addLine(to: CGPoint(x: 56, y: 78))
                    p.addCurve(to: CGPoint(x: 70, y: 175), control1: CGPoint(x: 56, y: 120), control2: CGPoint(x: 70, y: 140))
                    p.addLine(to: CGPoint(x: 70, y: 286)); p.addQuadCurve(to: CGPoint(x: 62, y: 294), control: CGPoint(x: 70, y: 294))
                    p.addLine(to: CGPoint(x: 38, y: 294)); p.addQuadCurve(to: CGPoint(x: 30, y: 286), control: CGPoint(x: 30, y: 294))
                    p.addLine(to: CGPoint(x: 30, y: 175))
                    p.addCurve(to: CGPoint(x: 44, y: 78), control1: CGPoint(x: 30, y: 140), control2: CGPoint(x: 44, y: 120))
                    p.closeSubpath()
                }
            case .whisky:
                Path { p in
                    p.move(to: CGPoint(x: 41, y: 8)); p.addLine(to: CGPoint(x: 59, y: 8)); p.addLine(to: CGPoint(x: 59, y: 62))
                    p.addCurve(to: CGPoint(x: 84, y: 102), control1: CGPoint(x: 59, y: 80), control2: CGPoint(x: 84, y: 82))
                    p.addLine(to: CGPoint(x: 84, y: 288)); p.addQuadCurve(to: CGPoint(x: 78, y: 294), control: CGPoint(x: 84, y: 294))
                    p.addLine(to: CGPoint(x: 22, y: 294)); p.addQuadCurve(to: CGPoint(x: 16, y: 288), control: CGPoint(x: 16, y: 294))
                    p.addLine(to: CGPoint(x: 16, y: 102))
                    p.addCurve(to: CGPoint(x: 41, y: 62), control1: CGPoint(x: 16, y: 82), control2: CGPoint(x: 41, y: 80))
                    p.closeSubpath()
                }
            }
        }

        /// The neck's edges at the mouth, in the 100 × 300 drawing space.
        var neck: (left: CGFloat, right: CGFloat) {
            switch self {
            case .bordeaux: (42, 58)
            case .burgundy, .provence: (43, 57)
            case .champagne: (40, 60)
            case .flute: (44, 56)
            case .whisky: (41, 59)
            }
        }

        var capsuleHeight: CGFloat {
            switch self {
            case .bordeaux: 58
            case .burgundy: 52
            case .champagne: 92
            case .provence: 56
            case .flute: 64
            case .whisky: 34
            }
        }

        /// The glass's edges where the label is, in the 100 × 300 drawing space: the
        /// cylinder a turning label wraps.
        var barrel: (left: CGFloat, right: CGFloat) {
            switch self {
            case .bordeaux, .provence: (18, 82)
            case .burgundy, .whisky: (16, 84)
            case .champagne: (14, 86)
            case .flute: (30, 70)
            }
        }

        /// Where the paper label sits, in the 100 × 300 drawing space.
        var label: CGRect {
            switch self {
            case .bordeaux: CGRect(x: 19, y: 148, width: 62, height: 110)
            case .burgundy: CGRect(x: 17, y: 166, width: 66, height: 100)
            case .champagne: CGRect(x: 15, y: 166, width: 70, height: 100)
            case .provence: CGRect(x: 24, y: 206, width: 52, height: 74)
            case .flute: CGRect(x: 30, y: 192, width: 40, height: 82)
            case .whisky: CGRect(x: 16, y: 138, width: 68, height: 116)
            }
        }
    }

    enum Glass: Hashable {
        case green, olive, brown, pink, gold, amber

        /// Clear glass shows the wine through it, lightened.
        var isClear: Bool { [.pink, .gold, .amber].contains(self) }

        var gradient: Gradient {
            let colors: [UInt32] = switch self {
            case .green: [0x0A140D, 0x182E1E, 0xA5B0A8, 0x1F3A26, 0x15281A, 0x09110B]
            case .olive: [0x19190A, 0x3B3B18, 0xB6B6A5, 0x4A4A1E, 0x333315, 0x161609]
            case .brown: [0x190E06, 0x3B210E, 0xB6A9A0, 0x4A2A12, 0x331D0C, 0x160C05]
            case .pink: [0x55393B, 0xC28287, 0xF7C3C7, 0xF3A3A9, 0xAA7276, 0x483032]
            case .gold: [0x4A300A, 0xB07A1E, 0xF3D58A, 0xE2A83E, 0x9A6516, 0x3E2808]
            case .amber: [0x3A1E06, 0x9A5414, 0xE9B97A, 0xC77A26, 0x80430C, 0x2E1704]
            }
            return Gradient(stops: zip(colors, [0, 0.16, 0.3, 0.42, 0.78, 1]).map {
                .init(color: Color(hex: $0), location: $1)
            })
        }
    }

    enum Capsule: Hashable {
        case black, bordeaux, cream, gold, white, bronze, champagne, pink, wood, navy, green, terracotta

        var gradient: Gradient {
            let colors: [UInt32] = switch self {
            case .black: [0x0D0D0D, 0x8E8E8F, 0x1D1D1F, 0x0B0B0C]
            case .bordeaux: [0x360B0F, 0xBC8C90, 0x7A1A22, 0x300A0D]
            case .cream: [0x615E58, 0xEBE9E1, 0xD8D3C4, 0x56544E]
            case .gold: [0x5A4923, 0xE4D1A6, 0xC9A34E, 0x50411F]
            case .white: [0x686660, 0xF3F1EA, 0xE8E4D6, 0x5C5B55]
            case .bronze: [0x4F3E1B, 0xD7C49D, 0xB08A3C, 0x463718]
            case .champagne: [0x605128, 0xEBD9AC, 0xD7B45A, 0x564824]
            case .pink: [0x614B48, 0xEBD3CF, 0xD8A7A0, 0x564240]
            case .wood: [0x2A1A0E, 0x9A7454, 0x5A3A22, 0x24160B]
            case .navy: [0x0B1020, 0x8A90A6, 0x1C2440, 0x090D1A]
            case .green: [0x0E2414, 0x7FA088, 0x24502E, 0x0B1D10]
            case .terracotta: [0x4A1A0E, 0xD99A80, 0xA8442A, 0x40160B]
            }
            return Gradient(stops: zip(colors, [0, 0.3, 0.55, 1]).map {
                .init(color: Color(hex: $0), location: $1)
            })
        }
    }
}

// MARK: - Backdrop

/// The dark tinted ground a bottle stands on, after the wine's colour: deep red, old
/// gold, faded pink, or amber for what is not wine.
struct BottleBackdrop: View {
    let beverageType: BeverageType
    let color: WineColor?

    var body: some View {
        let (center, edge) = Self.tones(beverageType: beverageType, color: color)
        EllipticalGradient(
            colors: [center, edge],
            center: UnitPoint(x: 0.5, y: 0.3),
            startRadiusFraction: 0,
            endRadiusFraction: 0.8
        )
    }

    static func tones(beverageType: BeverageType, color: WineColor?) -> (Color, Color) {
        guard beverageType == .wine else { return (Color(hex: 0x5A3A1E), Color(hex: 0x170D05)) }
        return switch color {
        case .white: (Color(hex: 0x6B5A24), Color(hex: 0x1C1606))
        case .rosé: (Color(hex: 0x6E3440), Color(hex: 0x1F0B10))
        case .red, nil: (Color(hex: 0x5A1622), Color(hex: 0x16060A))
        }
    }
}

#Preview("Families") {
    HStack(alignment: .bottom, spacing: 12) {
        BottleArtwork(style: .of(id: "1", beverageType: .wine, subtype: nil, color: .red), producer: "Château Margaux", name: "Pavillon Rouge", vintage: 2015, height: 250)
        BottleArtwork(style: .of(id: "2", beverageType: .wine, subtype: nil, color: .white), producer: "Domaine Roulot", name: "Meursault Les Charmes", vintage: 2020, height: 250)
        BottleArtwork(style: .of(id: "3", beverageType: .wine, subtype: .sparkling, color: .white), producer: "Pierre Péters", name: "Blanc de Blancs", vintage: 2017, height: 250)
        BottleArtwork(style: .of(id: "4", beverageType: .wine, subtype: nil, color: .rosé), producer: "Domaine Tempier", name: "Bandol", vintage: 2023, height: 250)
    }
    .padding()
    .background(BottleBackdrop(beverageType: .wine, color: .red))
}

extension Color {
    /// Hex strings in the bundled artwork catalogues.
    init(artworkHex: String) {
        self.init(hex: UInt32(artworkHex.drop { $0 == "#" }, radix: 16) ?? 0)
    }

    /// A colour written as `0xRRGGBB`, the way the board's artboards spell them.
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
