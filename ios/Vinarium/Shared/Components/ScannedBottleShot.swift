import SwiftUI

extension BottleArtwork.ScannedBottle {
    /// The observed bottle: the glassmaker's outline it matches, bent to the proportions,
    /// the colours and the closure of the photo.
    @MainActor
    func shot(text: BottleArtwork.LabelText, legible: Bool, density: CGFloat) -> BottleShot {
        let g = geometry
        var papers: [BottlePhotograph.Paper] = []
        if let band = traits.neckBandColor { papers += neckBand(band, density: density) }
        let photo = labelPhoto.flatMap { UIImage(data: $0)?.cgImage }
        let rect = photo.map { fittedLabel(CGSize(width: $0.width, height: $0.height)) } ?? label
        if let photo {
            // Already round, and lit by the room it was taken in.
            let print = BottleShot.flat(rect.size, density: density) { context in
                let sheet = CGRect(origin: .zero, size: rect.size)
                context.drawLayer { layer in
                    layer.clip(to: outline(sheet))
                    layer.draw(Image(decorative: photo, scale: 1), in: sheet)
                }
            }
            papers += print.map { [.init(image: $0, rect: rect, wrap: nil, matter: .photograph)] } ?? []
        } else {
            let radius = labelTurn
            let wrap = isFlat ? nil : BottlePhotograph.Paper.Wrap(radius: radius, facing: rect.width, limit: 0.985)
            let sheet = CGRect(x: 0, y: 0, width: wrap?.length ?? rect.width, height: rect.height)
            let print = BottleShot.flat(sheet.size, density: density) { context in
                drawPaper(text, legible: legible, in: sheet, visible: isFlat ? rect.width : min(rect.width * 1.06, radius * 2.1), context: context)
            }
            let matter = traits.directPrint == true ? BottlePhotograph.Paper.Matter.print : .paper
            papers += print.map {
                [.init(image: $0, rect: rect, wrap: wrap, gilt: isGilded ? Self.goldInk : nil, matter: matter)]
            } ?? []
        }
        return BottleShot(
            subject: .bottle(.init(
                model: model, glass: glassTint, drink: drinkTint, closure: photographedClosure,
                place: .init(
                    width: Float(g.width), top: Float(g.top), bottom: 296, radius: Float(g.radius), neck: Float(g.neck),
                    shoulderStart: Float(g.shoulderStart), shoulderEnd: Float(g.shoulderEnd)
                )
            )),
            papers: papers, relief: relief(text, on: rect, density: density), density: density
        )
    }

    /// The outline it is photographed from. A Champagne bottle was photographed dressed, its
    /// cork and its wire under the foil; without one, its neck is bare.
    private var model: String {
        if silhouette == .champagne || geometry.contour == .champagne, ![.foil, .capsule].contains(closure) { return "champagneBare" }
        return geometry.contour?.rawValue ?? silhouette.rawValue
    }

    /// The label of a flask lies on a face, not round a barrel.
    private var isFlat: Bool {
        silhouette == .bourbon || [.square, .basquaise].contains(geometry.contour)
    }

    /// The radius the label turns round.
    private var labelTurn: CGFloat {
        if traits.neckLabel == true { return max(geometry.neck, label.width / 2) }
        return max(silhouette == .decanter ? geometry.radius : geometry.labelRadius, label.width / 2)
    }

    // MARK: - Colours

    /// What a millimetre stops of each light for a glass seen as `hex` on a photo, the two
    /// walls of a bottle and what reflects inside taken together.
    private var glassTint: BottlePhotograph.Tint {
        let seen = Self.exposed(glass)
        let clear = BottleArtwork.Glass.clearTint
        return .init((0..<3).map { max(clear[$0], -log(max(0.004, seen[$0])) / 7.2) })
    }

    /// A colour read on a photo carries the room's dimness: a pale one is brought back to
    /// what it lets through in full light, a dark one stays nearly as dark.
    private static func exposed(_ colour: UInt32) -> SIMD3<Float> {
        let seen = BottlePixels.light(colour), brightest = max(0.001, seen.max())
        return seen * max(1, min(1.35, 0.95 / brightest))
    }

    /// The drink's colour is only read through a clear glass.
    private var drinkTint: BottlePhotograph.Tint {
        let through = BottlePixels.light(glass)
        guard let observed = traits.liquidColor, through.min() > 0.4 else { return usualDrink }
        let across = 2 * (BottleGlassware.shipped?.bottles[model]?.radius ?? 38) * 0.9
        let seen = Self.exposed(observed)
        return .init((0..<3).map { -log(min(0.999, max(0.004, seen[$0]))) / across })
    }

    // MARK: - Closure

    /// Millimetres down the neck of the model for a length of the drawing.
    private func millimetres(_ length: CGFloat) -> Float {
        guard let model = BottleGlassware.shipped?.bottles[model] else { return Float(length) }
        let g = geometry, neck = g.shoulderStart - g.top, start = CGFloat(model.shoulder[0]), end = CGFloat(model.shoulder[1])
        guard length > neck else { return Float(length * start / neck) }
        return Float(start + (length - neck) * (end - start) / (g.shoulderEnd - g.shoulderStart))
    }

    private var photographedClosure: BottlePhotograph.Closure {
        let g = geometry
        let observed = proportions.capsuleHeight.map { $0 * g.bounds.height / 100 }
        func length(_ usual: CGFloat) -> Float {
            millimetres(min(g.shoulderStart - g.top - 5, max(18, observed ?? usual)))
        }
        let standard: CGFloat = switch silhouette {
        case .clavelin, .taperedRose: 68
        case .flute, .alsace, .mosel: 60
        default: 46
        }
        let usual = g.contour.map { $0.capsule(on: g.bounds.height) } ?? standard
        let channels = BottlePixels.light(cap), light = Self.luma(cap)
        // A gold foil is a mirror, a black one a lacquer.
        let metal: Float = channels.x > channels.y && channels.y > channels.z && channels.x - channels.z > 0.25 ? 0.62
            : light < 45 ? 0.2 : light > 190 ? 0.35 : 0.45
        let band = light > 190 ? BottlePhotograph.Band(from: 2, to: 3.2, colour: 0xC99A45) : nil
        return switch closure {
        case .foil:
            .foil(length: millimetres(min(g.shoulderEnd - 4 - g.top, max(30, observed ?? 104))), colour: cap, metal: metal, band: nil)
        case .capsule: .foil(length: length(usual), colour: cap, metal: metal, band: band)
        case .wax: .wax(length: length(usual), colour: cap)
        case .screw: .screw(length: length(min(usual, 58)), colour: cap)
        case .crown: .crown(cap)
        case .wood: .wood(cap)
        case .cork: .cork(cap)
        case .cage: .cage(cap)
        case .swing: .swing(cap)
        case .stopper: .stopper(cap)
        }
    }

    /// The paper round the neck, edged with gold.
    @MainActor
    private func neckBand(_ colour: UInt32, density: CGFloat) -> [BottlePhotograph.Paper] {
        let g = geometry
        let rect = CGRect(x: g.width / 2 - g.neck * 1.08, y: g.shoulderStart - 17, width: g.neck * 2.16, height: 15)
        let wrap = BottlePhotograph.Paper.Wrap(radius: g.neck * 1.08, facing: rect.width, limit: 0.985)
        let sheet = CGRect(x: 0, y: 0, width: wrap.length, height: rect.height)
        let print = BottleShot.flat(sheet.size, density: density) { context in
            context.fill(Path(sheet), with: .color(Color(hex: colour)))
            context.fill(Path(CGRect(x: 0, y: 12, width: sheet.width, height: 1.2)), with: .color(Color(hex: Self.goldInk)))
        }
        return print.map { [.init(image: $0, rect: rect, wrap: wrap, gilt: Self.goldInk)] } ?? []
    }

    // MARK: - Relief

    /// What is cut or moulded in the glass, over the whole drawing.
    @MainActor
    private func relief(_ text: BottleArtwork.LabelText, on label: CGRect, density: CGFloat) -> CGImage? {
        let fanned = silhouette == .decanter && traits.ribbed != false
        let ribbed = silhouette != .decanter && (traits.ribbed == true || silhouette == .faceted && traits.ribbed != false)
        guard fanned || ribbed || traits.embossed == true else { return nil }
        return BottleShot.flat(CGSize(width: geometry.width, height: 300), density: density) { context in
            if fanned { drawFan(context) }
            if ribbed { drawRibs(silhouette == .faceted ? 5 : 12, context) }
            guard traits.embossed == true else { return }
            if silhouette == .swingTop { drawMouldedName(text, below: label, context: context) } else { drawSeal(text, context) }
        }
    }
}
