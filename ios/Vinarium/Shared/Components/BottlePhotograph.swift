import Accelerate
import CoreGraphics
import Foundation

/// Takes the picture of a bottle: colours the glass and the drink through the lengths of
/// `BottleGlassware`, closes the neck, then wraps the papers round the body and lights them
/// with the light measured there. The labels are drawn flat by the app (`BottleStudio`), so
/// any name fits; nothing here knows what they say.
enum BottlePhotograph {
    /// How much of red, green and blue light a millimetre stops.
    typealias Tint = SIMD3<Float>

    struct Band: Hashable, Sendable {
        /// Millimetres above the foot of the foil.
        let from: Float
        let to: Float
        let colour: UInt32
    }

    enum Closure: Hashable, Sendable {
        /// Lengths in millimetres down the neck; `metal` from 0, a lacquer, to 1, a mirror.
        case foil(length: Float, colour: UInt32, metal: Float, band: Band?)
        case wax(length: Float, colour: UInt32)
        case screw(length: Float, colour: UInt32)
        case crown(UInt32), wood(UInt32), cork(UInt32), cage(UInt32), swing(UInt32), stopper(UInt32)

        /// Its picture among the closures, its colour and how far it stands above the glass.
        fileprivate var piece: (name: String, colour: UInt32, over: Float)? {
            switch self {
            case .foil, .wax: nil
            case .screw(_, let colour): ("screw", colour, 1.6)
            case .crown(let colour): ("crown", colour, 3.4)
            case .wood(let colour): ("wood", colour, 16.6)
            case .cork(let colour): ("cork", colour, 9.8)
            case .cage(let colour): ("cage", colour, 20.6)
            case .swing(let colour): ("swing", colour, 16.2)
            case .stopper(let colour): ("stopper", colour, 34)
            }
        }

        /// A stopper goes down inside the neck, seen through the glass.
        fileprivate var plug: UInt32? {
            switch self {
            case .wood, .cork, .cage: 0xB08A5A
            default: nil
            }
        }
    }

    /// Where the bottle stands in the drawing, in its units (`BottleArtwork`: 300 to the height).
    struct Place: Hashable, Sendable {
        var width: Float
        var top: Float
        var bottom: Float
        var radius: Float
        var neck: Float
        var shoulderStart: Float
        var shoulderEnd: Float
    }

    struct Bottle: Hashable, Sendable {
        var model: String
        var glass: Tint
        var drink: Tint
        var closure: Closure
        var place: Place
    }

    /// A drink photographed whole beforehand, its paper blank: only the words are laid on it.
    struct Ready: Hashable, Sendable {
        let file: String
        /// The outline it was photographed from, whose sheet says how its paper is lit.
        let model: String
        let top: Float

        static let width: Float = 160
        static let bottom: Float = 296
    }

    enum Subject: Hashable, Sendable {
        case bottle(Bottle)
        case ready(Ready)
    }

    /// Something laid on the glass, drawn flat.
    struct Paper: Sendable {
        enum Matter: Sendable {
            case paper
            /// A photograph is already lit.
            case photograph
            /// Ink without a paper: no edge, no shade around it.
            case print
        }

        /// How a paper turns round the glass, in the units of the drawing.
        struct Wrap: Hashable, Sendable {
            let radius: CGFloat
            /// The angle covered on each side of the middle.
            let reach: CGFloat

            init(radius: CGFloat, reach: CGFloat) {
                self.radius = radius
                self.reach = reach
            }

            /// What looks `width` wide face on; `limit` keeps the edge off the rim of the glass.
            init(radius: CGFloat, facing width: CGFloat, limit: CGFloat) {
                self.init(radius: radius, reach: asin(min(limit, width / (2 * radius))))
            }

            /// The width of the paper laid flat.
            var length: CGFloat { 2 * radius * reach }
        }

        let image: CGImage
        /// Where it shows, seen face on.
        let rect: CGRect
        /// nil on the flat face of a square bottle.
        let wrap: Wrap?
        /// The colour of its gold ink, which shines like the leaf it stands for.
        var gilt: UInt32?
        var matter = Matter.paper
    }

    /// How far the camera stood, in millimetres.
    private static let distance: Float = 1500

    // MARK: - The bottle

    /// A bottle without its label, in the pixels of the drawing.
    final class Blank: Sendable {
        let light: [BottlePlate]
        let alpha: BottlePlate
        /// How much of each pixel the glass covers, however clear it is.
        let cover: BottlePlate
        /// The light a white paper would send back, and a gilding.
        let onPaper: BottlePlate
        let onGilt: BottlePlate
        /// Pixels in a millimetre.
        let scale: Float
        /// The height the camera stood at.
        let eye: Float

        init(light: [BottlePlate], alpha: BottlePlate, cover: BottlePlate, onPaper: BottlePlate, onGilt: BottlePlate, scale: Float, eye: Float) {
            self.light = light
            self.alpha = alpha
            self.cover = cover
            self.onPaper = onPaper
            self.onGilt = onGilt
            self.scale = scale
            self.eye = eye
        }

        var bytes: Int { alpha.count * 7 * 4 }
    }

    private final class Key: NSObject {
        let subject: Subject
        let density: Float
        init(_ subject: Subject, _ density: Float) {
            self.subject = subject
            self.density = density
        }
        override var hash: Int { subject.hashValue ^ density.hashValue }
        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? Key else { return false }
            return subject == other.subject && density == other.density
        }
    }

    /// The same glass serves many wines of a cellar. NSCache is safe from any thread.
    nonisolated(unsafe) private static let blanks: NSCache<Key, Blank> = {
        let cache = NSCache<Key, Blank>()
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()

    /// `density` is the number of pixels in a unit of the drawing.
    static func blank(_ subject: Subject, density: Float) -> Blank? {
        // Under a tenth of a pixel there is nothing left of a neck to work out.
        guard density >= 0.1 else { return nil }
        let key = Key(subject, density)
        if let hit = blanks.object(forKey: key) { return hit }
        let made = switch subject {
        case .bottle(let bottle): blank(bottle, density: density)
        case .ready(let ready): blank(ready, density: density)
        }
        guard let made else { return nil }
        blanks.setObject(made, forKey: key, cost: made.bytes)
        return made
    }

    private static func blank(_ bottle: Bottle, density: Float) -> Blank? {
        guard let ware = BottleGlassware.shipped, let model = ware.bottles[bottle.model],
              let sheet = ware.sheet(of: bottle.model) else { return nil }
        let place = bottle.place
        let (mouth, throat) = seat(of: bottle.closure, on: place, neck: ware.closureNeck)
        let unit = (place.bottom - mouth) / model.height
        let fine = min(ware.density, unit * density * max(1, place.radius / (model.radius * unit)))
        guard let (w, h) = model.size(at: fine / ware.density) else { return nil }
        let film = coloured(bottle, ware, model, sheet, width: w, height: h)
        var plates = placed(film, of: model, at: place, mouth: mouth, density: density)
        let glass = plates.removeLast()
        var light = Array(plates[0..<3]), alpha = plates[3]
        let neck = (place.shoulderStart - mouth) / model.shoulder[0]
        close(bottle.closure, ware: ware, throat: throat * density, neck: neck * density, mouth: mouth * density, light: &light, alpha: &alpha)
        return Blank(
            light: light, alpha: alpha, cover: glass, onPaper: plates[4], onGilt: plates[5],
            scale: unit * density, eye: (mouth + (model.height - BottleGlassware.margin) / 2 * unit) * density
        )
    }

    /// Where the mouth stands under its closure and the units in a millimetre of it. What
    /// stands on the mouth takes its room from the neck and is cut to its width; on a neck too
    /// short for it, it shrinks rather than reach the shoulder.
    static func seat(of closure: Closure, on place: Place, neck: Float) -> (mouth: Float, throat: Float) {
        let over = closure.piece?.over ?? 0
        let throat = min(place.neck / neck, 0.65 * (place.shoulderStart - place.top) / max(over, 1))
        return (place.top + over * throat, throat)
    }

    private static func blank(_ ready: Ready, density: Float) -> Blank? {
        guard let ware = BottleGlassware.shipped, let model = ware.bottles[ready.model],
              let sheet = ware.sheet(of: ready.model), let photograph = BottleGlassware.sheet(ready.file) else { return nil }
        let unit = (Ready.bottom - ready.top) / model.height
        let place = Place(
            width: Ready.width, top: ready.top, bottom: Ready.bottom, radius: model.radius * unit, neck: model.neck * unit,
            shoulderStart: ready.top + model.shoulder[0] * unit, shoulderEnd: ready.top + model.shoulder[1] * unit
        )
        guard let (w, h) = model.size(at: min(1, unit * density / ware.density)) else { return nil }
        let layers = ["L", "G", "a"].map { ware.layer($0, of: model, in: sheet, width: w, height: h) }
        let plates = placed(layers, of: model, at: place, mouth: ready.top, density: density)
        let pixels = photograph.pixels, columns = plates[0].width, lines = plates[0].height
        let alpha = pixels.channel(3)
        return Blank(
            light: (0..<3).map { (pixels.light($0) * alpha).scaled(width: columns, height: lines) },
            alpha: alpha.scaled(width: columns, height: lines).clipped(0...1), cover: plates[2], onPaper: plates[0], onGilt: plates[1],
            scale: unit * density, eye: (ready.top + (model.height - BottleGlassware.margin) / 2 * unit) * density
        )
    }

    /// From the glassmaker's outline to the bottle asked for, height by height. The last of
    /// `film` is what the glass covers.
    private static func placed(
        _ film: [BottlePlate], of model: BottleGlassware.Model, at place: Place, mouth: Float, density: Float
    ) -> [BottlePlate] {
        let cover = film[film.count - 1], w = cover.width, h = cover.height
        let throat = place.neck / model.neck, margin = BottleGlassware.margin
        let across = Float(w) / (2 * model.half), down = Float(h) / (model.height + 2 * margin)
        let from = model.shoulder[0], to = model.shoulder[1]
        let columns = Int((place.width * density).rounded()), lines = Int((300 * density).rounded())
        var rows = [Float](), offsets = [Float](), steps = [Float]()
        for line in 0..<lines {
            let y = (Float(line) + 0.5) / density
            let depth = if y <= place.shoulderStart {
                (y - mouth) * from / (place.shoulderStart - mouth)
            } else if y <= place.shoulderEnd {
                from + (y - place.shoulderStart) * (to - from) / (place.shoulderEnd - place.shoulderStart)
            } else {
                to + (y - place.shoulderEnd) * (model.height - to) / (place.bottom - place.shoulderEnd)
            }
            let row = (depth + margin) * down - 0.5
            let real = vDSP.sum(cover.row(min(h - 1, max(0, Int(row.rounded()))))) / across / 2
            let half = real <= model.neck
                ? real * throat
                : place.neck + (real - model.neck) * (place.radius - place.neck) / (model.radius - model.neck)
            let step = across / ((real > 1 ? half / real : throat) * density)
            rows.append(row)
            offsets.append((0.5 - Float(columns) / 2) * step + Float(w) / 2 - 0.5)
            steps.append(step)
        }
        return film.map { $0.resampled(width: columns, rows: rows, offsets: offsets, steps: steps) }
    }

    /// Red, green, blue, alpha, light on paper, light on gilt, cover: the glass, the drink and
    /// the foil in their colours, still in the outline of the model.
    private static func coloured(
        _ bottle: Bottle, _ ware: BottleGlassware, _ model: BottleGlassware.Model, _ sheet: BottleGlassware.Sheet, width: Int, height: Int
    ) -> [BottlePlate] {
        func layer(_ name: String) -> BottlePlate { ware.layer(name, of: model, in: sheet, width: width, height: height) }
        let cover = layer("a"), clear = layer("t0"), mirror = layer("r0"), warm = layer("cr"), cool = layer("cb")
        let glassNear = layer("g1"), glassFar = layer("g2"), drinkNear = layer("l1"), drinkFar = layer("l2")
        let inside = layer("ri"), insideGlass = layer("rg"), insideDrink = layer("rl")
        // The light that crosses is not a single ray: the more a colour stops, the shorter the
        // ways that still bring any. The sheets hold two such lengths, for a pale and a dark one.
        func share(_ stop: Float, pale: Float, dark: Float) -> Float {
            min(1, max(-0.5, log(max(stop, 1e-6) / pale) / log(dark / pale)))
        }
        var through = [BottlePlate](), back = [BottlePlate]()
        let outside = [mirror * warm, mirror * ((warm + cool) * -1 + 3).clipped(0...3), mirror * cool]
        for colour in 0..<3 {
            let glass = bottle.glass[colour], drink = bottle.drink[colour]
            let g = share(glass, pale: 0.05, dark: 0.35), d = share(drink, pale: 0.004, dark: 0.04)
            through.append(clear * BottlePlate.blend([
                (glassNear, glass * (1 - g)), (glassFar, glass * g), (drinkNear, drink * (1 - d)), (drinkFar, drink * d),
            ]).clipped(0...60).decay)
            back.append(outside[colour] + inside * BottlePlate.blend([(insideGlass, glass), (insideDrink, drink)]).decay)
        }
        // A clear glass lets the page through; a tinted one is lit from behind by the studio.
        let faintest = through[0].with(vDSP.minimum(through[0].values, vDSP.minimum(through[1].values, through[2].values)))
        let ramp = ((faintest + -0.4) * (1 / 0.46)).clipped(0...1)
        var see = ramp * ramp * (ramp * -2 + 3) * 0.97
        let fit = model.neck / ware.closureNeck, scale = Float(width) / (2 * model.half)
        if let plug = bottle.closure.plug, let picture = ware.closures["plug"], let piece = piece("plug", ware, scale: scale * fit) {
            var solid = BottlePlate(width: width, height: height)
            let x = (width - piece.alpha.width) / 2, y = Int(((BottleGlassware.margin - picture.over * fit) * scale).rounded())
            solid.replace(x: x, y: y, with: piece.alpha)
            let tone = BottlePixels.light(plug)
            for colour in 0..<3 {
                var cork = BottlePlate(width: width, height: height)
                cork.replace(x: x, y: y, with: (piece.black[colour] + piece.white[colour] * tone[colour]) * exp(-bottle.glass[colour] * 5))
                through[colour] = through[colour].under(cork, cover: solid)
            }
            see = see * solid.complement
        }
        let lit = see.complement
        var light = (0..<3).map { back[$0] + through[$0].clipped(0...1.05) * lit * 0.95 }
        var alpha = cover * lit
        switch bottle.closure {
        case .foil(let length, let colour, let metal, let band):
            dress(&light, &alpha, ware, model, sheet, length: length, colour: colour, metal: metal, band: band, drips: false)
        case .wax(let length, let colour):
            dress(&light, &alpha, ware, model, sheet, length: length, colour: colour, metal: 0, band: nil, drips: true)
        default: break
        }
        return light + [alpha, layer("L"), layer("G"), cover]
    }

    /// The foil pressed on the neck, cut `length` millimetres down.
    private static func dress(
        _ light: inout [BottlePlate], _ alpha: inout BottlePlate, _ ware: BottleGlassware, _ model: BottleGlassware.Model,
        _ sheet: BottleGlassware.Sheet, length: Float, colour: UInt32, metal: Float, band: Band?, drips: Bool
    ) {
        guard let photographed = model.foil, let tile = model.tiles["f"], let whole = model.tiles["a"] else { return }
        let margin = BottleGlassware.margin
        let w = alpha.width, across = Float(w) / Float(whole[2]), down = Float(alpha.height) / Float(whole[3])
        let side = Int(((Float(w) - Float(tile[2]) * across) / 2).rounded()), width = w - 2 * side
        let height = min(alpha.height, Int((Float(tile[3]) * down).rounded()))
        let scale = down * ware.density
        func layer(_ name: String) -> BottlePlate { ware.layer(name, of: model, in: sheet, width: width, height: height) }
        let cover = layer("f")
        let black = layer("b0") * (1 - metal) + layer("b1") * metal, white = layer("d0") * (1 - metal) + layer("d1") * metal
        let foot = min(length, photographed - 2)
        // Seen from the height of the body, the round edge of the foil climbs in the middle.
        let round = (0..<width).map { column -> Float in
            let x = (Float(column) + 0.5 - Float(width) / 2) / scale / (model.neck * 1.08)
            let climb = -(model.height / 2 - foot) * model.neck / distance * sqrt(max(0, 1 - x * x))
            guard drips else { return climb }
            return climb + 1.6 + 1.5 * sin(x * 5.3 + 0.6) + 1.1 * sin(x * 11 + 2.1)
        }
        /// 1 above the edge set `rise` millimetres over the foot, 0 under it.
        func above(_ rise: Float, _ y: Float) -> [Float] {
            vDSP.clip(vDSP.add(multiplication: (round, scale), (foot - rise - y) * scale + 0.5), to: 0...1)
        }
        let tone = BottlePixels.light(colour), trim = band.map { BottlePixels.light($0.colour) }
        for line in 0..<alpha.height {
            let y = (Float(line) + 0.5) / scale - margin
            guard y < foot + 12 else { break }
            let start = line * w + side, columns = start..<(start + width)
            var kept = above(0, y)
            // The shade the foil drops on the glass, just under its edge.
            let depth = vDSP.clip(vDSP.add(y - foot, vDSP.multiply(-1, round)), to: 0...20)
            let shade = vDSP.add(1, vDSP.multiply(-0.5, vForce.exp(vDSP.multiply(-1 / 1.4, depth))))
            for index in 0..<3 {
                light[index].values.replaceSubrange(columns, with: vDSP.multiply(light[index].values[columns], shade))
            }
            guard line < height else { continue }
            let paint = band.map { vDSP.subtract(above($0.from, y), above($0.to, y)) }
            for index in 0..<3 {
                var hue = [Float](repeating: tone[index], count: width)
                if let paint, let trim {
                    hue = vDSP.add(hue, vDSP.multiply(trim[index] - tone[index], paint))
                }
                let leaf = vDSP.multiply(kept, vDSP.add(black.row(line), vDSP.multiply(hue, white.row(line))))
                let held = vDSP.add(1, vDSP.multiply(-1, vDSP.multiply(kept, cover.row(line))))
                light[index].values.replaceSubrange(columns, with: vDSP.add(vDSP.multiply(light[index].values[columns], held), leaf))
            }
            kept = vDSP.multiply(kept, cover.row(line))
            let held = vDSP.add(1, vDSP.multiply(-1, kept))
            alpha.values.replaceSubrange(columns, with: vDSP.add(vDSP.multiply(alpha.values[columns], held), kept))
        }
    }

    // MARK: - Closures

    private struct Piece {
        /// The light of the piece painted black, and what white paint adds to it.
        var black: [BottlePlate]
        var white: [BottlePlate]
        var alpha: BottlePlate
    }

    /// A closure at `scale` pixels to the millimetre; a cap `length` long keeps its thread and its ring.
    private static func piece(_ name: String, _ ware: BottleGlassware, scale: Float, length: Float? = nil) -> Piece? {
        guard let picture = ware.closures[name], let sheet = ware.sheet(of: "closures") else { return nil }
        let rect = picture.rect
        let w = Int((picture.half * scale).rounded()) * 2, h = Int(((picture.over + picture.bottom) * scale).rounded())
        guard w > 2, h > 2 else { return nil }
        func plate(_ band: Int, _ channel: Int) -> BottlePlate {
            let kept = sheet.pixels.channel(channel, x: rect[0], y: rect[1] + band * rect[3], width: rect[2], height: rect[3])
                .scaled(width: w, height: h)
            guard let length else { return kept }
            // 17 mm of thread at the top, 6 of ring at the foot, plain metal between them.
            let long = picture.bottom - 2, cut = max(26, length)
            let rows = (0..<Int(((picture.over + cut + 2) * scale).rounded())).map { line -> Float in
                let y = (Float(line) + 0.5) / scale - picture.over
                let from: Float = 17, to = cut - 6
                let read = y < from ? y : y > to ? y - cut + long : from + (y - from) * (long - 6 - from) / (to - from)
                return (read + picture.over) * scale - 0.5
            }
            return kept.resampled(width: w, rows: rows, offsets: rows.map { _ in 0 }, steps: rows.map { _ in 1 })
        }
        func lit(_ band: Int) -> [BottlePlate] { (0..<3).map { let kept = plate(band, $0).clipped(0...1); return kept * kept * 6 } }
        return Piece(black: lit(0), white: lit(1), alpha: plate(2, 1).clipped(0...1))
    }

    /// Puts what closes the bottle on its mouth. `throat` is the pixels in a millimetre of the
    /// closure, `neck` in a millimetre down the neck.
    private static func close(
        _ closure: Closure, ware: BottleGlassware, throat: Float, neck: Float, mouth: Float, light: inout [BottlePlate], alpha: inout BottlePlate
    ) {
        guard let (name, colour, _) = closure.piece, let picture = ware.closures[name] else { return }
        var length: Float?
        if case .screw(let asked, _) = closure { length = asked * neck / throat }
        guard let piece = piece(name, ware, scale: throat, length: length) else { return }
        let x = (alpha.width - piece.alpha.width) / 2, y = Int((mouth - picture.over * throat).rounded())
        var solid = BottlePlate(width: alpha.width, height: min(alpha.height, y + piece.alpha.height + Int(6 * throat) + 1))
        solid.replace(x: x, y: y, with: piece.alpha)
        if let length {
            // The glass was photographed with the lip of a cork, wider than a screw cap: it goes under it.
            let hidden = BottlePlate(width: alpha.width, height: min(alpha.height, max(1, Int(mouth + (max(26, length) - 1) * throat))))
            alpha.replace(x: 0, y: 0, with: hidden)
            for index in 0..<3 { light[index].replace(x: 0, y: 0, with: hidden) }
        }
        // The shade it drops on the glass below.
        let shade = (solid.blurred(0.9 * throat).shifted(x: 0, y: Int((1.4 * throat).rounded())) - solid).clipped(0...1) * -0.6 + 1
        let tone = BottlePixels.light(colour)
        for index in 0..<3 {
            var paint = BottlePlate(width: solid.width, height: solid.height)
            paint.replace(x: x, y: y, with: piece.black[index] + piece.white[index] * tone[index])
            let part = light[index].cropped(x: 0, y: 0, width: solid.width, height: solid.height)
            light[index].replace(x: 0, y: 0, with: (part * shade).under(paint, cover: solid))
        }
        let part = alpha.cropped(x: 0, y: 0, width: solid.width, height: solid.height)
        alpha.replace(x: 0, y: 0, with: part.under(solid, cover: solid))
    }

    // MARK: - The picture

    /// The bottle with its papers. `relief` is drawn over the glass and under the papers, over
    /// the whole drawing: what is moulded in the glass.
    static func picture(of subject: Subject, papers: [Paper], relief: CGImage? = nil, density: CGFloat) -> CGImage? {
        guard let blank = blank(subject, density: Float(density)) else { return nil }
        var light = blank.light, alpha = blank.alpha
        if let relief, let pixels = BottlePixels(relief, width: alpha.width, height: alpha.height) {
            let cover = pixels.channel(3) * blank.cover
            for index in 0..<3 { light[index] = light[index].under(pixels.light(index) * cover, cover: cover) }
            alpha = alpha.under(cover, cover: cover)
        }
        for paper in papers { lay(paper, on: blank, density: Float(density), light: &light, alpha: &alpha) }
        return BottlePixels.picture(light, alpha: alpha)
    }

    /// Wraps a paper round the glass and lights it.
    private static func lay(_ paper: Paper, on blank: Blank, density: Float, light: inout [BottlePlate], alpha: inout BottlePlate) {
        guard let pixels = BottlePixels(paper.image) else { return }
        let scale = blank.scale, middle = Float(alpha.width) / 2
        let rect = (
            top: Float(paper.rect.minY) * density, height: Float(paper.rect.height) * density, width: Float(paper.rect.width) * density
        )
        let room = Int((3 * scale).rounded(.up)) + 2
        let left = max(0, Int(middle - rect.width / 2) - room), right = min(alpha.width, Int(middle + rect.width / 2) + room)
        let top = max(0, Int(rect.top) - room), bottom = min(alpha.height, Int(rect.top + rect.height) + room)
        guard right > left + 4, bottom > top + 4 else { return }
        let w = right - left, h = bottom - top

        // Where each column of the picture falls on the flat paper, and how much closer the
        // camera sees it there than at the edge of the glass.
        let far = distance * scale
        var places = [Float](), nearer = [Float]()
        for column in 0..<w {
            let x = Float(left + column) + 0.5 - middle
            guard let wrap = paper.wrap else {
                places.append((x / rect.width + 0.5) * Float(pixels.width) + 0.5)
                nearer.append(1)
                continue
            }
            let radius = Float(wrap.radius) * density, reach = Float(wrap.reach)
            let angle = asin(min(1, max(-1, x / radius)))
            let zoom = far / (far - radius * cos(angle))
            let turn = x / (radius * zoom)
            places.append(abs(turn) >= 1 ? 0 : (asin(turn) / (2 * reach) + 0.5) * Float(pixels.width) + 0.5)
            nearer.append(zoom)
        }
        /// A clear hair round the paper, so its cut is as fine as the rest.
        func bordered(_ plate: BottlePlate) -> BottlePlate {
            var result = BottlePlate(width: plate.width + 2, height: plate.height + 2)
            result.replace(x: 1, y: 1, with: plate)
            return result
        }
        let part = { (plate: BottlePlate) in plate.cropped(x: left, y: top, width: w, height: h) }
        let glass = part(blank.cover)
        func wrapped(_ plate: BottlePlate) -> BottlePlate {
            let columns = bordered(plate).gathered(at: places).transposed
            let read = Float(pixels.height) / rect.height
            let offsets = nearer.map { zoom -> Float in
                ((Float(top) + 0.5 - blank.eye) / zoom + blank.eye - rect.top) * read + 0.5
            }
            return columns.resampled(width: h, rows: (0..<w).map(Float.init), offsets: offsets, steps: nearer.map { read / $0 }).transposed * glass
        }
        let flat = pixels.channel(3)
        let cover = wrapped(flat)
        let ink = (0..<3).map { wrapped(pixels.light($0) * flat) }
        let gilt = paper.gilt.map { wrapped(leaf(pixels, colour: $0) * flat) }
        let mirrored = part(blank.onGilt)

        guard var lit = studio(part(blank.onPaper), where: cover) else { return }
        if paper.matter == .photograph { lit = lit * 0.55 + 0.45 }

        // The cut of the paper catches the light on the left; its grain shows from close by.
        let cut = (cover - cover.shifted(x: 1, y: 1)).clipped(-1...1)
        let grain = grain(width: w, height: h, scale: scale)
        var relief = BottlePlate.blend([(grain, paper.matter == .photograph ? 0 : 1), (cut, paper.matter == .print ? 0 : 0.22)]) + 1
        var shine: BottlePlate?
        if let gilt {
            let soft = gilt.blurred(0.16 * scale)
            let slope = ((soft.shifted(x: -1, y: 0) - soft.shifted(x: 1, y: 0)) * 0.4 + (soft.shifted(x: 0, y: -1) - soft.shifted(x: 0, y: 1)) * 0.5)
            let pressed = (slope * (scale * 0.9)).clipped(-1...1)
            relief = relief + pressed * gilt.complement * -0.16
            shine = ((mirrored.blurred(0.9 * scale) * 0.95 + pressed * 0.3 + 0.17) * (grain * 7 + 1)).clipped(0.03...3)
        }
        let share = lit * relief, gloss = mirrored * cover * 0.012
        var laid = (0..<3).map { ink[$0] * share * [1.035, 1, 0.96][$0] + gloss }
        if let gilt, let shine {
            let hue = BottlePixels.light(0xDAAC5C)
            // On a white paper, leaf stays darker than the paper, or thin type goes.
            let plain = cover - gilt
            let luma = BottlePlate.blend([(ink[0], 1 / 3), (ink[1], 1 / 3), (ink[2], 1 / 3)])
            let weight = plain.clipped(0...1).blurred(1.6 * scale) + 1e-3
            let around = (luma * gilt.complement).blurred(1.6 * scale)
            let pale = around.with(vDSP.clip(vDSP.multiply(1 / 0.3, vDSP.add(-0.35, vDSP.divide(around.values, weight.values))), to: 0...1))
            for index in 0..<3 {
                let gold = shine * (sqrt(hue[index]) * [1.1, 1.02, 0.92][index])
                let limit = lit * [0.56, 0.37, 0.13][index] + 0.012
                let kept = gold.with(vDSP.minimum(gold.values, vDSP.add(vDSP.multiply(gold.values, pale.complement.values), vDSP.multiply(limit.values, pale.values))))
                laid[index] = laid[index] * gilt.complement + kept * gilt
            }
        }
        // The shade the paper casts on the glass round it.
        let drop = max(1, 0.45 * scale), depth: Float = paper.matter == .print ? 0 : -0.55
        let shade = (cover.blurred(0.55 * scale).shifted(x: Int((drop * 0.6).rounded()), y: Int((drop * 1.2).rounded())) - cover).clipped(0...1) * depth + 1
        for index in 0..<3 {
            light[index].replace(x: left, y: top, with: (part(light[index]) * shade).under(laid[index], cover: cover))
        }
        alpha.replace(x: left, y: top, with: part(alpha).under(cover, cover: cover))
    }

    /// The light of the studio on a paper, evened: a room lights the far side of a label too.
    private static func studio(_ measured: BottlePlate, where cover: BottlePlate) -> BottlePlate? {
        var seen = [Float]()
        for index in stride(from: 0, to: cover.count, by: 13) where cover.values[index] > 0.5 { seen.append(measured.values[index]) }
        guard !seen.isEmpty else { return nil }
        seen.sort()
        let bright = max(0.05, seen[min(seen.count - 1, seen.count * 4 / 5)])
        let lit = vForce.pow(
            bases: vDSP.clip(vDSP.multiply(0.98 / bright, measured.values), to: 1e-3...8),
            exponents: [Float](repeating: 0.72, count: measured.count)
        )
        // Over a white paper, light rolls off rather than burns.
        let over = vDSP.clip(vDSP.add(-0.8, lit), to: 0...8)
        let held = vDSP.multiply(0.35, vDSP.add(1, vDSP.multiply(-1, vForce.exp(vDSP.multiply(-1 / 0.35, over)))))
        return measured.with(vDSP.add(vDSP.clip(lit, to: 0...0.8), held))
    }

    /// A bottle whose label turns: its glass stays still, and so does the shade the label
    /// passes under.
    struct Turntable: Sendable {
        let glass: CGImage
        let shade: CGImage
        /// The height the camera stood at and how far, in units of the drawing.
        let eye: CGFloat
        let distance: CGFloat
    }

    static func turntable(_ bottle: Bottle, density: CGFloat) -> Turntable? {
        guard let blank = blank(.bottle(bottle), density: Float(density)),
              let glass = BottlePixels.picture(blank.light, alpha: blank.alpha) else { return nil }
        // The barrel alone says how bright the light is; the neck is never papered.
        var barrel = blank.cover
        let shoulder = min(barrel.height, Int(bottle.place.shoulderEnd * Float(density))) * barrel.width
        barrel.values.replaceSubrange(0..<shoulder, with: repeatElement(0, count: shoulder))
        guard let lit = studio(blank.onPaper, where: barrel) else { return nil }
        // Laid over the paper as a black veil, thick where little light comes.
        let shown = vForce.pow(bases: vDSP.clip(lit.values, to: 1e-3...1), exponents: [Float](repeating: 1 / 2.2, count: lit.count))
        let veil = lit.with(vDSP.add(1, vDSP.multiply(-1, shown))) * blank.cover
        let black = BottlePlate(width: lit.width, height: lit.height)
        guard let shade = BottlePixels.picture([black, black, black], alpha: veil) else { return nil }
        return Turntable(
            glass: glass, shade: shade, eye: CGFloat(blank.eye) / density, distance: CGFloat(distance * blank.scale) / density
        )
    }

    /// What of a flat label is printed in gold: the pixels near its gold ink.
    private static func leaf(_ pixels: BottlePixels, colour: UInt32) -> BottlePlate {
        let hue = [Float(colour >> 16 & 255), Float(colour >> 8 & 255), Float(colour & 255)]
        var away = [Float](repeating: 0, count: pixels.width * pixels.height)
        for index in 0..<3 {
            let gap = vDSP.add(-hue[index] / 255, pixels.channel(index).values)
            vDSP.add(multiplication: (gap, gap), away, result: &away)
        }
        return BottlePlate(width: pixels.width, height: pixels.height, values: vDSP.clip(vDSP.add(1, vDSP.multiply(-255 / 75, vForce.sqrt(away))), to: 0...1))
    }

    /// The gold of a label's inks, when one is a gold.
    static func gold(among inks: [UInt32]) -> UInt32? {
        inks.first { hex in
            let r = Int(hex >> 16 & 255), g = Int(hex >> 8 & 255), b = Int(hex & 255)
            return r > g && g > b && r - b > 70 && r < 230 && Double(g) / Double(r) > 0.68
        }
    }

    // MARK: - Paper grain

    /// Noise of one spread, the same at each launch.
    private static let noise: BottlePlate = {
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        let side = 256
        let values = (0..<(side * side)).map { _ -> Float in
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return Float(state >> 40) / Float(1 << 24) * 2 - 1
        }
        return BottlePlate(width: side, height: side, values: values)
    }()

    /// Fibres and clouds of a laid paper, about 2 % of its light.
    private static func grain(width: Int, height: Int, scale: Float) -> BottlePlate {
        func even(_ plate: BottlePlate) -> BottlePlate { plate * (1 / max(1e-6, sqrt(vDSP.meanSquare(plate.values)))) }
        let tile = BottlePlate.blend([
            (even(noise.blurred(max(0.6, 0.22 * scale))), 0.018), (even(noise.blurred(1.4 * scale)), 0.012),
        ])
        var result = BottlePlate(width: width, height: height)
        for y in stride(from: 0, to: height, by: tile.height) {
            for x in stride(from: 0, to: width, by: tile.width) { result.replace(x: x, y: y, with: tile) }
        }
        return result
    }
}
