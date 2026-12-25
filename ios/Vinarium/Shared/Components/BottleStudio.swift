import SwiftUI
import UIKit

/// Everything a bottle's photograph is taken from: its glass and its papers, already drawn
/// flat. SwiftUI draws the papers, on the main actor; the picture itself is worked out by
/// `BottlePhotograph`, on any thread.
struct BottleShot: Sendable {
    let subject: BottlePhotograph.Subject
    let papers: [BottlePhotograph.Paper]
    /// What is moulded in the glass, over the whole drawing.
    var relief: CGImage?
    /// Pixels in a unit of the drawing.
    let density: CGFloat

    func develop() -> CGImage? {
        BottlePhotograph.picture(of: subject, papers: papers, relief: relief, density: density)
    }

    /// Draws a paper laid flat, a little finer than the picture it goes in.
    @MainActor
    static func flat(_ size: CGSize, density: CGFloat, draw: @escaping (GraphicsContext) -> Void) -> CGImage? {
        guard size.width > 0, size.height > 0 else { return nil }
        let renderer = ImageRenderer(
            content: Canvas { context, _ in draw(context) }.frame(width: size.width, height: size.height)
        )
        renderer.scale = density * 1.35
        return renderer.cgImage
    }
}

// MARK: - Setting the shot

extension BottleArtwork {
    @MainActor
    static func shot(style: Style, text: LabelText, legible: Bool, density: CGFloat) -> BottleShot {
        if let scan = style.scan { return scan.shot(text: text, legible: legible, density: density) }
        if let drink = style.template { return drink.shot(text: text, density: density) }
        let shape = style.shape, look = style.look, wrap = shape.wrap
        let sheet = CGRect(x: 0, y: 0, width: wrap.length, height: shape.label.height)
        let paper = BottleShot.flat(sheet.size, density: density) { context in
            if legible {
                drawLegibleLabel(look, text: text, in: sheet, context: context)
            } else {
                drawLabel(look, text: text, in: sheet, context: context)
            }
        }
        let gilt = BottlePhotograph.gold(among: [look.accent, look.ink, look.mark])
        return BottleShot(
            subject: .bottle(style.bottle),
            papers: paper.map { [.init(image: $0, rect: shape.label, wrap: wrap, gilt: gilt)] } ?? [],
            density: density
        )
    }
}

extension BottleArtwork.Style {
    /// The bottle of a wine nobody photographed, without its label.
    var bottle: BottlePhotograph.Bottle {
        let contour = shape.contour, unit = 286 / contour.height, foil = capsule.foil
        return BottlePhotograph.Bottle(
            model: contour.rawValue, glass: glass.tint(holding: drink), drink: drink,
            closure: .foil(length: Float((shape.capsuleHeight - 8) / unit), colour: foil.colour, metal: foil.metal, band: nil),
            place: .init(
                width: 100, top: 8, bottom: 294, radius: Float(contour.radius * unit), neck: Float(contour.neck * unit),
                shoulderStart: Float(8 + contour.shoulder.start * unit), shoulderEnd: Float(8 + contour.shoulder.end * unit)
            )
        )
    }
}

extension BottleArtwork.Shape {
    /// The paper round the glass: it stops short of the rim, where it would only be a line.
    var wrap: BottlePhotograph.Paper.Wrap {
        .init(radius: (barrel.right - barrel.left) / 2, facing: label.width, limit: 0.92)
    }
}

extension BottleArtwork {
    /// What a millimetre of the drink stops of red, green and blue light.
    nonisolated static func tint(of type: BeverageType, subtype: BeverageSubtype?, color: WineColor?, family: LabelFamily) -> BottlePhotograph.Tint {
        let water: BottlePhotograph.Tint = [0.0004, 0.0001, 0.0002], amber: BottlePhotograph.Tint = [0.003, 0.0165, 0.066]
        switch type {
        case .wine:
            switch color {
            case .rosé: return [0.0010, 0.0108, 0.0135]
            case .white:
                let sweet = family == .sweet || [.sweet, .lateHarvest, .vinJaune, .fortified, .porto].contains(subtype)
                return sweet ? [0.0016, 0.0085, 0.040] : [0.0010, 0.0024, 0.0105]
            case .red: return [0.045, 0.24, 0.18]
            case nil: return family == .sweet ? [0.0016, 0.0085, 0.040] : [0.045, 0.24, 0.18]
            }
        case .beer:
            return switch subtype {
            case .amber, .ipa, .triple: [0.0045, 0.0135, 0.055]
            case .stout, .brune: [0.09, 0.2, 0.3]
            default: [0.0018, 0.0065, 0.03]
            }
        case .spirit:
            return switch subtype {
            case .cognac: [0.0036, 0.0225, 0.085]
            case .armagnac: [0.0075, 0.044, 0.16]
            case .rum: [0.0045, 0.023, 0.085]
            case .gin, .vodka, .eauDeVie: water
            case .tequila: [0.0010, 0.0024, 0.0105]
            case .liqueur: [0.019, 0.0118, 0.056]
            default: amber
            }
        case .cider: return [0.0016, 0.0075, 0.034]
        case .sake: return water
        case .other: return [0.003, 0.004, 0.006]
        }
    }
}

extension BottleArtwork.Glass {
    static let clearTint: BottlePhotograph.Tint = [0.0022, 0.0010, 0.0016]

    /// The glasshouses' tints. A drink that stops the light is kept in the darker one.
    func tint(holding drink: BottlePhotograph.Tint) -> BottlePhotograph.Tint {
        switch self {
        case .green where drink.y > 0.1, .brown where drink.y > 0.1: [0.60, 0.36, 0.74]
        case .green: [0.415, 0.27, 0.70]
        case .brown: [0.27, 0.44, 1.1]
        case .olive: [0.235, 0.225, 0.66]
        case .pink, .gold, .amber: Self.clearTint
        }
    }
}

extension BottleArtwork.Capsule {
    /// The colour of the foil and how much of a mirror it is.
    var foil: (colour: UInt32, metal: Float) {
        switch self {
        case .black: (0x1B1B1D, 0.2)
        case .bordeaux: (0x6E1620, 0.45)
        case .gold: (0xC39A48, 0.6)
        case .bronze: (0xA8823A, 0.6)
        case .champagne: (0xCFA957, 0.62)
        case .pink: (0xD3A29B, 0.45)
        case .navy: (0x1A2340, 0.4)
        case .green: (0x1F4A2A, 0.45)
        case .terracotta: (0xA0402A, 0.3)
        case .white: (0xE8E4D6, 0.15)
        case .cream: (0xE9E2CF, 0.35)
        case .wood: (0x5A3A22, 0)
        }
    }
}

// MARK: - A drink photographed whole

extension BeverageArtwork.Bottle {
    @MainActor
    func shot(text: BottleArtwork.LabelText, density: CGFloat) -> BottleShot {
        let wrap = paper.radius.flatMap { radius in paper.reach.map { BottlePhotograph.Paper.Wrap(radius: radius, reach: $0) } }
        let sheet = CGRect(x: 0, y: 0, width: wrap?.length ?? paper.width, height: paper.height)
        let words = BottleShot.flat(sheet.size, density: density) { write(text, in: sheet, context: $0) }
        let rect = CGRect(x: 80 - paper.width / 2, y: paper.top, width: paper.width, height: paper.height)
        let gilt = name.gilt ? name.ink : kind.gilt ? kind.ink : nil
        return BottleShot(
            subject: .ready(.init(file: file, model: model, top: Float(top))),
            papers: words.map { [.init(image: $0, rect: rect, wrap: wrap, gilt: gilt.map(UInt32.init(artworkHex:)), matter: .print)] } ?? [],
            density: density
        )
    }

    /// The name on its lines, as large as its room allows, and the kind of drink on its own.
    private func write(_ text: BottleArtwork.LabelText, in sheet: CGRect, context: GraphicsContext) {
        let pen = LabelPen(context: context), face = LabelPen.Face.named(name.font)
        let title = name.capitals ? text.name.uppercased() : text.name
        let words = title.split(separator: " ").map { (word: String($0), glued: false) }
        let room = (name.to - name.from) * sheet.height * 1.02, width = name.width * sheet.width
        var size = name.size * sheet.height, lines = [title]
        // Each number of lines, evenly long, and the largest size it holds at.
        let ways = (1...min(4, max(1, words.count))).map { count in
            let (lines, held) = pen.evened(words, face, at: size, width: width, lines: count, tracking: name.tracking)
            return (lines: lines, size: min(held, room / CGFloat(count) / name.leading))
        }
        while size > 1 {
            // The fewest lines that hold at this size.
            if let fitting = ways.first(where: { $0.size >= size }) {
                lines = fitting.lines
                break
            }
            size *= 0.965
        }
        let step = size * name.leading
        let middle = sheet.minY + (name.from + name.to) / 2 * sheet.height
        for (index, line) in lines.enumerated() {
            pen.write(
                line, face, size, Color(artworkHex: name.ink), tracking: name.tracking * size, x: sheet.midX,
                y: middle + (CGFloat(index) - CGFloat(lines.count - 1) / 2) * step + size * 0.345, maxWidth: width
            )
        }
        if let mention = text.kind {
            let size = kind.size * sheet.height
            pen.write(
                mention.uppercased(), .named(kind.font), size, Color(artworkHex: kind.ink), tracking: kind.tracking * size,
                x: sheet.midX, y: sheet.minY + kind.y * sheet.height, maxWidth: kind.width.map { $0 * sheet.width } ?? max(width, paper.width * 0.8)
            )
        }
    }
}
