import SwiftUI
import UIKit

/// A whole bottle with its label written on it: a photograph worked out from the glass of
/// its shape and from the label of the wine's family (see `BottleLabel.swift`), a framed
/// château label on a Bordeaux bottle, a domaine label on a Burgundy one, a shield on a
/// Champagne, a veil on a Provence flute. Scans use the observed label and bottle.
/// Unscanned drinks that are not wine use the shipped photograph of their type or subtype.
/// Laid out in a 300-unit-tall space scaled to `height`. `BottleDarkroom` develops it off the
/// main thread and keeps it: a bottle already seen shows at once, a new one fades in.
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
    /// The bottle already developed, for a card flattened by an `ImageRenderer`, which
    /// waits for nothing.
    var developed: UIImage? = nil

    /// A bottle and what its label says, before it is drawn at any size.
    struct Labelled: Equatable {
        let style: Style
        let text: LabelText
    }

    @Environment(\.displayScale) private var displayScale
    @State private var picture: UIImage?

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
        let order = BottleOrder(
            style: style,
            text: LabelText(
                producer: producer, name: name, vintage: vintage,
                appellation: appellation, classification: classification, kind: style.kind
            ),
            legible: legible, height: height, displayScale: displayScale
        )
        return ZStack {
            // A wine that changes keeps its last picture until the new one is ready.
            if let picture = developed ?? BottleDarkroom.picture(of: order) ?? picture {
                Image(uiImage: picture).resizable()
            }
        }
        .frame(width: style.canvasWidth * scale, height: height)
        // The glass sits on its background like an object, not a sticker.
        .shadow(color: .black.opacity(0.35), radius: 4 * max(scale, 0.5), y: 4 * max(scale, 0.5))
        .accessibilityHidden(true)
        .task(id: order) {
            guard developed == nil, height > 0 else { return }
            if let ready = BottleDarkroom.picture(of: order) {
                picture = ready
                return
            }
            let fresh = await BottleDarkroom.develop(order)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { picture = fresh }
        }
    }
}

// MARK: - Style

extension BottleArtwork {
    struct Style: Hashable {
        let shape: Shape
        let glass: Glass
        let capsule: Capsule
        let look: LabelLook
        /// What the bottle holds, by the light it stops.
        var drink = BottleArtwork.tint(of: .wine, subtype: nil, color: .red, family: .chateau)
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
        /// it, and each shape carries its paper at its own height (above the waist of a Provence flute).
        var labelCenter: CGPoint {
            if let scan { return CGPoint(x: scan.label.midX, y: scan.label.midY) }
            guard let template else { return CGPoint(x: shape.label.midX, y: shape.label.midY) }
            return CGPoint(x: canvasWidth / 2, y: template.paper.top + template.paper.height / 2)
        }

        /// Width of the actual glass and position of its foot, excluding transparent
        /// margins. Used by the portrait tiles to keep the facts clear of the glass.
        var outline: CGRect {
            if let scan { return scan.geometry.bounds }
            guard let template else { return shape.path.boundingRect }
            return CGRect(
                x: (canvasWidth - template.glassWidth) / 2, y: template.top,
                width: template.glassWidth, height: CGFloat(BottlePhotograph.Ready.bottom) - template.top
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
            var style = Style(
                shape: shape, glass: glass, capsule: look.capsule, look: look,
                drink: tint(of: beverageType, subtype: subtype, color: color, family: family), kind: kind
            )
            if let traits = traits {
                style.scan = ScannedBottle(
                    id: id, traits: traits, type: beverageType, subtype: subtype, color: color, family: family, fallback: style
                )
            } else if beverageType != .wine {
                let key = BeverageArtwork.key(for: beverageType, subtype: subtype)
                style.template = BeverageArtwork.shipped?.bottles[key]
            }
            return style
        }
    }

    enum Shape: Hashable {
        case bordeaux, burgundy, champagne, provence, flute, whisky

        /// The real bottle this one is photographed from.
        var contour: BottleContour {
            switch self {
            case .bordeaux: .bordeaux
            case .burgundy: .burgundy
            case .champagne: .champagne
            case .provence: .provence
            case .flute: .flute
            case .whisky: .whisky
            }
        }

        var path: Path { contour.path(x: 50, top: 8, bottom: 294) }

        var capsuleHeight: CGFloat {
            switch self {
            case .bordeaux, .provence: 62
            case .burgundy, .flute: 60
            case .champagne: 112
            case .whisky: 34
            }
        }

        /// The glass's edges where the label is, in the 100 × 300 drawing space: the
        /// cylinder a turning label wraps.
        var barrel: (left: CGFloat, right: CGFloat) {
            switch self {
            case .bordeaux: (14, 86)
            case .burgundy, .champagne: (10, 90)
            case .provence: (19, 81)
            case .flute: (16.6, 83.4)
            case .whisky: (4.8, 95.2)
            }
        }

        /// Where the paper label sits, in the 100 × 300 drawing space.
        var label: CGRect {
            switch self {
            case .bordeaux: CGRect(x: 15.5, y: 146, width: 69, height: 108)
            case .burgundy: CGRect(x: 12, y: 180, width: 76, height: 92)
            case .champagne: CGRect(x: 12, y: 186, width: 76, height: 90)
            case .provence: CGRect(x: 23, y: 164, width: 54, height: 66)
            case .flute: CGRect(x: 17.5, y: 190, width: 65, height: 86)
            case .whisky: CGRect(x: 9, y: 142, width: 82, height: 106)
            }
        }
    }

    enum Glass: Hashable {
        case green, olive, brown, pink, gold, amber
    }

    enum Capsule: Hashable {
        case black, bordeaux, cream, gold, white, bronze, champagne, pink, wood, navy, green, terracotta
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

extension UInt32 {
    /// Hex strings in the bundled artwork catalogues, as `0xRRGGBB`.
    init(artworkHex: String) {
        self = UInt32(artworkHex.drop { $0 == "#" }, radix: 16) ?? 0
    }
}

extension Color {
    init(artworkHex: String) {
        self.init(hex: UInt32(artworkHex: artworkHex))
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
