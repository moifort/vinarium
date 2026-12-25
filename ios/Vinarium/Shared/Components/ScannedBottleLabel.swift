import SwiftUI

extension BottleArtwork.ScannedBottle {
    /// The name down the strip of paper, over the brewer's red seal.
    private func drawVertical(
        _ name: String, face: LabelPen.Face, in rect: CGRect, ink: Color, seal: Color, context: GraphicsContext
    ) {
        let stamp = rect.width * 0.34
        context.fill(
            Path(ellipseIn: CGRect(
                x: rect.midX - stamp / 2, y: rect.maxY - stamp * 1.8, width: stamp, height: stamp
            )),
            with: .color(seal)
        )
        let room = rect.height - stamp * 2.6
        var column = context
        column.translateBy(x: rect.midX, y: rect.minY + stamp * 0.5 + room / 2)
        column.rotate(by: .degrees(90))
        let size = rect.width * 0.46
        LabelPen(context: column).write(name, face, size, ink, x: 0, y: size * 0.34, maxWidth: room)
    }

    /// The gold and the silver of a leaf, as inks: the photograph makes the gold one shine.
    static let goldInk: UInt32 = 0xD6A552
    private static let silverInk: UInt32 = 0xC6C9CD

    private static func channels(_ rgb: UInt32) -> [Int] { [Int(rgb >> 16 & 255), Int(rgb >> 8 & 255), Int(rgb & 255)] }

    private static func isSilver(_ rgb: UInt32) -> Bool {
        let channels = channels(rgb)
        return channels.allSatisfy { $0 > 115 && abs($0 - channels[0]) < 22 }
    }

    /// Whether the label carries gold leaf its paper does not drown.
    var isGilded: Bool {
        let golden = traits.metallic && !(traits.accent.map(Self.isSilver) ?? false)
            || traits.titleMetallic == true && !Self.isSilver(traits.ink)
        let gap = zip(Self.channels(traits.paper), Self.channels(Self.goldInk)).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) }
        return golden && gap > 110 * 110
    }

    /// Draws the paper flat over `sheet`. It turns round the glass afterwards, so what is
    /// read keeps to the `visible` width in its middle.
    func drawPaper(_ text: BottleArtwork.LabelText, legible: Bool, in sheet: CGRect, visible: CGFloat, context: GraphicsContext) {
        let direct = traits.directPrint == true
        let medallion = traits.shape == .oval
        // The narrowest collar and a full wrap use the same artwork.
        let unit = min(1, min(sheet.width, sheet.height) / 82)
        // The metal rim of a carafe's medallion stands round its paper.
        let rect = medallion && silhouette == .decanter ? sheet.insetBy(dx: 4.8 * unit, dy: 4.8 * unit) : sheet
        let paper = outline(rect)
        let ink = Color(hex: traits.ink)
        let ornament = Color(hex: traits.accent ?? traits.ink)
        let metal = Color(hex: traits.accent.map(Self.isSilver) ?? false ? Self.silverInk : Self.goldInk)
        let motif = traits.metallic ? metal : ornament
        if !direct {
            if medallion, silhouette == .decanter {
                let rim = Path(ellipseIn: rect.insetBy(dx: -4 * unit, dy: -4 * unit))
                context.fill(rim, with: .color(.black.opacity(0.35)))
                context.stroke(rim, with: .color(metal), lineWidth: 1.4 * unit)
            }
            context.fill(paper, with: .color(Color(hex: traits.paper)))
        }
        var print = context
        print.clip(to: paper)
        // The band takes its place first; the rest of the label is laid out in what it leaves.
        let bandColour = traits.bandColor ?? traits.accent ?? traits.ink
        let crown = crown(of: rect)
        var zone = CGRect(x: rect.minX, y: rect.minY + crown, width: rect.width, height: rect.height - crown)
        var strip: CGRect?
        if traits.band, let place = traits.bandPlace, place != .middle, !medallion {
            let height = rect.height * 0.115
            strip = CGRect(x: rect.minX, y: place == .top ? zone.minY : zone.maxY - height, width: rect.width, height: height)
            zone.size.height -= height
            if place == .top { zone.origin.y += height }
        }
        if traits.cut == .crenellated, crown > 0, !direct { drawWall(rect, crown: crown, context: print) }
        if traits.frame {
            for inset: CGFloat in [3, 4.6] {
                let d = inset * unit
                let plain = strip != nil || ![nil, .straight, .arched].contains(traits.cut)
                let line = plain ? Path(zone.insetBy(dx: d, dy: d)) : outline(rect.insetBy(dx: d, dy: d))
                print.stroke(line, with: .color(motif), lineWidth: (inset == 3 ? 0.9 : 0.35) * unit)
            }
        }
        let pen = LabelPen(context: print)
        let x = rect.midX
        let h = zone.height
        let width = (min(rect.width, visible) - (traits.frame ? 13 : 7) * unit) * (medallion ? 0.93 : 1)
        let face: LabelPen.Face = switch traits.typeface {
        case .garalde: .baskervilleBold
        case .didone: .didotBold
        case .geometricSans: .avenirHeavy
        case .humanistSans: .optimaBold
        case .blackletter: .blackletter
        case .slab: .slab
        case .hand: .hand
        case .script: .snellRoundhand
        }
        let name = traits.capitals ? text.name.uppercased() : text.name
        func mentions(beside title: String) -> [String] {
            [text.kind, text.appellation, text.classification].compactMap { $0 }
                .filter { !$0.isEmpty && !title.localizedCaseInsensitiveContains($0) }
        }
        if isVertical, h > rect.width * 1.6 {
            drawVertical(name, face: face, in: rect, ink: ink, seal: ornament, context: print)
            return
        }
        if medallion, silhouette == .taperedRose, traits.emblem != .none, !traits.band,
           traits.capitals, (2...12).contains(name.count), (0.8...1.25).contains(rect.width / h) {
            drawRoundel(name, detail: mentions(beside: name).first, vintage: text.vintage, face: face,
                        in: rect, ink: ink, accent: motif, context: print)
            return
        }
        if medallion, silhouette == .decanter, !traits.band,
           let grade = text.name.split(separator: " ").last,
           ["VS", "VSOP", "XO", "XXO"].contains(grade.uppercased().replacingOccurrences(of: ".", with: "")) {
            let prefix = text.name[..<grade.startIndex].trimmingCharacters(in: .whitespaces)
            let house = prefix.isEmpty ? text.producer : prefix
            drawCartouche(house: house, grade: String(grade), detail: mentions(beside: name).first, face: face,
                           in: rect, ink: ink, accent: motif, context: print)
            return
        }
        let prominent = traits.typeface == .blackletter || traits.typeface == .script
        let titleSize = min(width * (legible ? 0.34 : 0.28), h * (prominent ? 0.30 : 0.21))
        // Keep short names together and reserve a separate area for the motif
        // above longer names. On two lines the ascenders start at 0.34 h.
        // A name that climbs needs its height too, and leaves what the estate is beside it, level.
        let slant = CGFloat(traits.titleSlant ?? 0) * .pi / 180
        let climb = abs(tan(slant)), run = climb > 0 ? min(width, 0.3 * h / climb) : width
        let estate = climb > 0 ? text.titles.last.flatMap(BottleArtwork.LabelText.estate(of:)) : nil
        let titles = (estate.map { [$0.name] } ?? text.titles).map { traits.capitals ? $0.uppercased() : $0 }
        var (lines, measured, title) = pen.wrap(titles, face, from: titleSize, to: titleSize * 0.66,
                                                width: run, lines: name.count <= 10 ? 1 : 2)
        if climb > 0, lines.count > 1 {
            let single = pen.wrap(titles, face, from: titleSize, to: titleSize * 0.66, width: run, lines: 1)
            if single.size >= titleSize * 0.34 { (lines, measured, title) = single }
        }
        let others = mentions(beside: title)
        let detail = strip == nil ? others.first : others.dropFirst().first
        // A castle wall is the castle: no second one on it.
        let emblem = traits.cut == .crenellated && traits.emblem == .castle ? .none : traits.emblem
        let size = lines.count == 1 ? measured : min(measured, h * (climb > 0 ? 0.12 : 0.145))
        // A band at the foot takes the vintage's place: the year goes to the empty top.
        let crowned = strip != nil && traits.bandPlace == .bottom && emblem == .none && (text.producer ?? "").isEmpty
        let center = zone.midY + (crowned ? 0.06 : emblem == .none ? -0.035 : 0.04) * h
        // Keep descenders clear of the lower band, even for a two-line title.
        let lastBaseline = zone.minY + (crowned ? 0.78 : 0.67) * h - size * 0.22
        let titleY = min(center + size * (lines.count == 1 ? 0.33 : -0.17),
                         lastBaseline - CGFloat(lines.count - 1) * size)
        if emblem != .none {
            var c = print
            c.translateBy(x: x, y: zone.minY + h * (lines.count == 1 ? 0.245 : 0.208))
            let scale = min(h / (lines.count == 1 ? 82 : 115), width / (medallion ? 56 : 40))
            c.scaleBy(x: scale, y: scale)
            drawEmblem(c, colour: motif, ink: ink)
        } else if let producer = text.producer, !producer.isEmpty, !name.localizedCaseInsensitiveContains(producer) {
            pen.write(producer.uppercased(), .copperplateBold, h * 0.068, ink, tracking: 0.6,
                      x: x, y: zone.minY + h * 0.22, maxWidth: width * (medallion ? 0.65 : 0.84))
        }
        if let estate {
            let word = traits.capitals ? estate.kind.uppercased() : estate.kind
            let foot = titleY - size * 1.3
            pen.write(word, face, h * 0.085, ink, x: slant > 0 ? x - width / 2 : x + width / 2,
                      y: foot, align: slant > 0 ? .leading : .trailing, maxWidth: width * 0.45)
        }
        let titleInk = traits.titleMetallic == true ? Color(hex: Self.isSilver(traits.ink) ? Self.silverInk : Self.goldInk) : ink
        // The letters stand, their baseline climbs.
        var sloped = print
        if climb > 0 {
            sloped.concatenate(CGAffineTransform(a: 1, b: -tan(slant), c: 0, d: 1, tx: 0, ty: x * tan(slant)))
        }
        for (index, line) in lines.enumerated() {
            LabelPen(context: sloped).write(
                line, face, size, titleInk, tracking: direct && traits.capitals ? size * 0.08 : 0,
                x: x, y: titleY + CGFloat(index) * size, maxWidth: run
            )
        }
        if let strip {
            print.fill(Path(strip), with: .color(Color(hex: bandColour)))
            if let mention = others.first {
                let leaf = (traits.metallic || traits.titleMetallic == true) && Self.luma(bandColour) < 90
                pen.write(mention.uppercased(), .copperplateBold, strip.height * 0.56, leaf ? metal : Self.contrastingInk(on: bandColour),
                          tracking: 0.8 * unit, x: x, y: strip.midY + strip.height * 0.2, maxWidth: width * 0.86)
            }
        }
        let bandY = zone.minY + h * 0.75
        let stripLabel = direct && traits.band && silhouette == .bourbon
        if stripLabel {
            // Only the small strip below the silk-screened name is paper.
            let strip = CGRect(x: rect.minX, y: bandY - h * 0.05, width: rect.width * (text.vintage == nil ? 1 : 0.74), height: h * 0.24)
            print.fill(Path(strip), with: .color(Color(hex: traits.paper)))
            print.fill(Path(CGRect(x: strip.minX, y: strip.minY, width: strip.width, height: strip.height * 0.21)), with: .color(motif))
            if let detail {
                pen.write(detail.uppercased(), .copperplateBold, h * 0.08, Self.contrastingInk(on: traits.paper), tracking: unit * 0.7,
                          x: strip.midX, y: strip.midY + h * 0.04, maxWidth: strip.width * 0.9)
            }
        } else if traits.band, strip == nil {
            let band = CGRect(x: rect.minX, y: bandY - h * 0.063, width: rect.width, height: h * 0.126)
            print.fill(Path(band), with: .color(Color(hex: bandColour)))
        }
        if let detail, !stripLabel {
            pen.write(detail.uppercased(), .copperplateBold, h * 0.069,
                      traits.band && strip == nil ? Self.contrastingInk(on: bandColour) : ink, tracking: 0.7 * unit,
                      x: x, y: crowned && text.vintage != nil ? zone.minY + 0.92 * h : bandY + 0.022 * h,
                      maxWidth: width * (medallion ? 0.66 : crowned ? 0.92 : 0.79))
        }
        if let vintage = text.vintage, crowned {
            pen.write(String(vintage), .baskervilleBold, h * 0.08, ink, tracking: 0.8 * unit, x: x, y: zone.minY + h * 0.13, maxWidth: width * 0.45)
            // The one lit window of the tower the paper stands for.
            if traits.cut == .crenellated, traits.emblem == .castle {
                let pane = CGRect(x: x - h * 0.02, y: zone.minY + h * 0.175, width: h * 0.04, height: h * 0.06)
                print.fill(UnevenRoundedRectangle(topLeadingRadius: h * 0.02, topTrailingRadius: h * 0.02).path(in: pane), with: .color(motif))
            }
        } else if let vintage = text.vintage {
            pen.write(String(vintage), .baskervilleBold, h * 0.086, ink, x: stripLabel ? x + rect.width * 0.36 : x,
                      y: zone.minY + h * 0.889, maxWidth: width * (stripLabel ? 0.2 : 0.45))
        } else if silhouette == .clavelin, let producer = text.producer, traits.emblem != .none {
            pen.write(producer, .snellRoundhand, h * 0.1, motif, x: x + width * 0.25,
                      y: zone.minY + h * 0.88, maxWidth: width * 0.34)
        }
    }

    /// What the cut of the paper takes from its top, where nothing is written.
    private func crown(of rect: CGRect) -> CGFloat {
        guard traits.shape != .oval, traits.shape != .shield else { return 0 }
        return switch traits.cut {
        case .arched: rect.height * 0.05
        case .crenellated: rect.height * 0.2
        case .scalloped, .torn: rect.height * 0.04
        case .straight, .notched, nil: 0
        }
    }

    /// The parapet a crenellated paper stands for: its courses of stone, and the row of
    /// pointed arches under the battlements.
    private func drawWall(_ rect: CGRect, crown: CGFloat, context: GraphicsContext) {
        let shade = Color(hex: LabelPen.shade(traits.paper, 0.5))
        let pen = LabelPen(context: context)
        let course = rect.height * 0.035, stone = course * 2.6
        for (row, y) in stride(from: rect.minY + crown, to: rect.maxY, by: course).enumerated() {
            var column = 0
            for x in stride(from: rect.minX - (row.isMultiple(of: 2) ? 0 : stone / 2), to: rect.maxX, by: stone) {
                column += 1
                // A few stones only, the way an engraver suggests a wall.
                guard (row * 7 + column * 5) % 6 < 2 else { continue }
                context.stroke(Path(CGRect(x: x, y: y, width: stone, height: course)), with: .color(shade.opacity(0.16)), lineWidth: 0.35)
            }
        }
        let foot = rect.minY + crown * 0.42, arch = rect.width / CGFloat(max(10, Int(rect.width / 5.2)))
        pen.stroke(Path { $0.move(to: CGPoint(x: rect.minX, y: foot)); $0.addLine(to: CGPoint(x: rect.maxX, y: foot)) }, shade.opacity(0.55), 0.6)
        for x in stride(from: rect.minX, to: rect.maxX - arch / 2, by: arch) {
            let tip = CGPoint(x: x + arch / 2, y: foot + crown * 0.06), spring = foot + crown * 0.34, base = foot + crown * 0.5
            let ogive = Path { p in
                p.move(to: CGPoint(x: x + arch * 0.1, y: base))
                p.addLine(to: CGPoint(x: x + arch * 0.1, y: spring))
                p.addQuadCurve(to: tip, control: CGPoint(x: x + arch * 0.14, y: foot + crown * 0.16))
                p.addQuadCurve(to: CGPoint(x: x + arch * 0.9, y: spring), control: CGPoint(x: x + arch * 0.86, y: foot + crown * 0.16))
                p.addLine(to: CGPoint(x: x + arch * 0.9, y: base))
            }
            context.fill(ogive, with: .linearGradient(
                Gradient(colors: [shade.opacity(0.5), shade.opacity(0)]),
                startPoint: CGPoint(x: 0, y: tip.y), endPoint: CGPoint(x: 0, y: base)
            ))
            pen.stroke(ogive, shade.opacity(0.5), 0.35)
        }
    }

    /// Keep the lettering at its photographed proportions even when the
    /// estimated placement was constrained by the shoulder or the heel.
    func fittedLabel(_ size: CGSize) -> CGRect {
        let bounds = label
        guard size.width > 0, size.height > 0 else { return bounds }
        let scale = min(bounds.width / size.width, bounds.height / size.height)
        let width = size.width * scale
        let height = size.height * scale
        return CGRect(x: bounds.midX - width / 2, y: bounds.midY - height / 2, width: width, height: height)
    }

    /// How light a colour reads, from 0 to 255.
    static func luma(_ rgb: UInt32) -> Int {
        zip(channels(rgb), [299, 587, 114]).reduce(0) { $0 + $1.0 * $1.1 } / 1000
    }

    private static func contrastingInk(on rgb: UInt32) -> Color { luma(rgb) > 148 ? .black : .white }

    /// Only elevate a cognac designation when it is actually part of the name.
    private func drawCartouche(
        house: String?, grade: String, detail: String?, face: LabelPen.Face,
        in rect: CGRect, ink: Color, accent: Color, context: GraphicsContext
    ) {
        let pen = LabelPen(context: context)
        let h = rect.height, w = rect.width
        var mark = context
        mark.translateBy(x: rect.midX, y: rect.minY + h * 0.23)
        let scale = min(h / 100, w / 70)
        mark.scaleBy(x: scale, y: scale)
        drawEmblem(mark, colour: ink, ink: ink)
        if let house {
            pen.write(traits.capitals ? house.uppercased() : house, face, h * 0.13, ink,
                      x: rect.midX, y: rect.minY + h * 0.45, maxWidth: w * 0.8)
        }
        pen.write(grade.uppercased(), .didotBold, h * 0.26, accent,
                  x: rect.midX, y: rect.minY + h * 0.70, maxWidth: w * 0.64)
        if let detail {
            pen.write(detail.uppercased(), .copperplateBold, h * 0.065, ink, tracking: w * 0.012,
                      x: rect.midX, y: rect.minY + h * 0.81, maxWidth: w * 0.49)
        }
    }

    /// The small Provence medallion leaves the centre free for the motif.
    private func drawRoundel(
        _ name: String, detail: String?, vintage: Int?, face: LabelPen.Face,
        in rect: CGRect, ink: Color, accent: Color, context: GraphicsContext
    ) {
        var local = context
        local.translateBy(x: rect.midX, y: rect.midY)
        local.scaleBy(x: rect.width / 100, y: rect.height / 100)
        let pen = LabelPen(context: local)
        let step = min(0.48, 2.22 / CGFloat(name.count))
        for (index, letter) in name.enumerated() {
            var glyph = local
            let angle = (CGFloat(index) - CGFloat(name.count - 1) / 2) * step
            glyph.rotate(by: .radians(Double(angle)))
            LabelPen(context: glyph).write(String(letter), face, 12, ink, x: 0, y: -30, maxWidth: 29 * step)
        }
        if let detail {
            pen.write(detail.uppercased(), .copperplateBold, 8, ink, tracking: 1, x: 0, y: 30, maxWidth: 53)
        }
        if let vintage {
            pen.write(String(vintage), .baskervilleBold, 7, ink, x: 0, y: detail == nil ? 30 : 38, maxWidth: 24)
        }
        local.scaleBy(x: 1.6, y: 1.6)
        drawEmblem(local, colour: accent, ink: ink)
    }

    /// A moulded wordmark catches light along one edge and shades the other.
    /// Leave it out if the main label already covers the body.
    func drawMouldedName(_ text: BottleArtwork.LabelText, below rect: CGRect, context: GraphicsContext) {
        let g = geometry
        let top = max(g.labelTop, rect.maxY) + 10
        let length = g.labelBottom - top - 8
        guard length > 48 else { return }
        var glass = context
        glass.translateBy(x: g.width / 2, y: top + length / 2)
        glass.rotate(by: .degrees(-90))
        let pen = LabelPen(context: glass)
        let size = min(g.labelRadius * 0.8, length * 0.32)
        let panel = CGRect(x: -length / 2, y: -size * 0.87, width: length, height: size * 1.74)
        let name = text.producer.flatMap { $0.isEmpty ? nil : $0 } ?? text.name
        for sign: CGFloat in [-1, 1] {
            let colour: Color = sign > 0 ? .black.opacity(0.55) : .white.opacity(0.5)
            let offset = sign * size * 0.024
            let pane = panel.offsetBy(dx: offset, dy: offset)
            pen.stroke(Path(roundedRect: pane, cornerRadius: size * 0.46), colour.opacity(0.7), size * 0.035)
            pen.write(name, .snellRoundhand, size, colour, x: offset, y: size * 0.27 + offset, maxWidth: length * 0.87)
        }
    }

    /// A paper cut along its top.
    private func cutOutline(_ r: CGRect, _ cut: BottleArtwork.LabelTraits.Cut) -> Path? {
        var top: [CGPoint] = []
        switch cut {
        case .straight: return nil
        case .arched:
            return Path { p in
                let rise = r.height * 0.1
                p.move(to: CGPoint(x: r.minX, y: r.minY + rise))
                p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + rise), control: CGPoint(x: r.midX, y: r.minY - rise))
                p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
                p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
                p.closeSubpath()
            }
        case .notched:
            return Path { p in
                let bite = min(r.width, r.height) * 0.09
                for corner in [
                    (CGPoint(x: r.minX, y: r.minY), 90.0), (CGPoint(x: r.maxX, y: r.minY), 180),
                    (CGPoint(x: r.maxX, y: r.maxY), 270), (CGPoint(x: r.minX, y: r.maxY), 0),
                ] {
                    p.addArc(center: corner.0, radius: bite, startAngle: .degrees(corner.1), endAngle: .degrees(corner.1 - 90), clockwise: true)
                }
                p.closeSubpath()
            }
        case .crenellated:
            // A merlon in the middle, and as much wall as sky.
            let count = max(5, Int(r.width / 9)) | 1, step = r.width / CGFloat(2 * count - 1), depth = min(r.height * 0.06, step * 1.3)
            for index in 0..<count {
                let x = r.minX + CGFloat(2 * index) * step
                top += [CGPoint(x: x, y: r.minY), CGPoint(x: x + step, y: r.minY)]
                if index < count - 1 { top += [CGPoint(x: x + step, y: r.minY + depth), CGPoint(x: x + 2 * step, y: r.minY + depth)] }
            }
        case .scalloped:
            let count = max(5, Int(r.width / 9)), step = r.width / CGFloat(count)
            for index in 0...(count * 8) {
                let x = r.minX + CGFloat(index) * step / 8
                top.append(CGPoint(x: x, y: r.minY + step * 0.36 * (1 - abs(sin(CGFloat(index) * .pi / 8)))))
            }
        case .torn:
            let count = max(12, Int(r.width / 1.6))
            for index in 0...count {
                let at = CGFloat(index)
                let rag = 0.5 + 0.28 * sin(at * 0.71) + 0.16 * sin(at * 1.93 + 1) + 0.1 * sin(at * 4.7 + 2)
                top.append(CGPoint(x: r.minX + at * r.width / CGFloat(count), y: r.minY + r.height * 0.035 * rag))
            }
        }
        return Path { p in
            p.addLines(top + [CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)])
            p.closeSubpath()
        }
    }

    func outline(_ r: CGRect) -> Path {
        if silhouette == .clavelin, traits.shape == .irregular {
            return Path { p in
                let top = r.minY + r.height * 0.18
                let rise = r.width * 0.245
                p.move(to: CGPoint(x: r.minX, y: top))
                p.addLine(to: CGPoint(x: r.midX - rise, y: top))
                p.addCurve(to: CGPoint(x: r.midX + rise, y: top),
                           control1: CGPoint(x: r.midX - rise * 0.86, y: r.minY - r.height * 0.06),
                           control2: CGPoint(x: r.midX + rise * 0.86, y: r.minY - r.height * 0.06))
                p.addLine(to: CGPoint(x: r.maxX, y: top))
                let bend = r.height * 0.05
                p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - bend))
                p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - bend), control: CGPoint(x: r.midX, y: r.maxY + bend))
                p.closeSubpath()
            }
        }
        switch traits.shape {
        case .square, .landscape, .portrait: return traits.cut.flatMap { cutOutline(r, $0) } ?? Path(r)
        case .oval: return Path(ellipseIn: r)
        case .irregular where traits.cut != nil && traits.cut != .straight: return cutOutline(r, traits.cut!) ?? Path(r)
        case .shield, .irregular:
            let shield = traits.shape == .shield
            return Path { p in
                let top = r.minY + r.height * (shield ? 0.08 : 0.24)
                p.move(to: CGPoint(x: r.minX, y: top))
                p.addQuadCurve(to: CGPoint(x: r.maxX, y: top), control: CGPoint(x: r.midX, y: 2 * r.minY - top))
                if shield {
                    p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.23))
                    p.addQuadCurve(to: CGPoint(x: r.midX, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY - 6))
                    p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - r.height * 0.23), control: CGPoint(x: r.minX, y: r.maxY - 6))
                } else {
                    p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
                    p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
                }
                p.closeSubpath()
            }
        }
    }

    private func drawEmblem(_ context: GraphicsContext, colour: Color, ink: Color) {
        let pen = LabelPen(context: context)
        switch traits.emblem {
        case .none: break
        case .castle: pen.castle(cx: 0, y: -7, ink: colour, paper: Color(hex: traits.paper))
        case .crest: pen.crest(cx: 0, y: -8, ink: colour, scale: 1.1)
        case .keys: pen.keys(cx: 0, y: 4, ink: colour, scale: 0.7)
        case .grapes: pen.grapes(cx: 0, y: -6, ink: colour, scale: 0.9)
        case .stars:
            for i in -1...1 { pen.star(CGFloat(i) * 9, 0, i == 0 ? 6 : 3.5, colour) }
        case .mountains:
            for offset: CGFloat in [0, 3, 5] {
                pen.stroke(Path { p in
                    p.addLines([CGPoint(x: -19, y: 3 + offset), CGPoint(x: -9, y: -4 + offset),
                                CGPoint(x: -6, y: -2 + offset), CGPoint(x: -1, y: -9 + offset),
                                CGPoint(x: 8, y: 0 + offset), CGPoint(x: 12, y: -3 + offset),
                                CGPoint(x: 19, y: 4 + offset)])
                }, colour, offset == 0 ? 0.9 : 0.45)
            }
        case .sun:
            let waves = traits.typeface == .geometricSans
            let radius: CGFloat = waves ? 12 : 4
            pen.fill(Path(ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius)), colour)
            if waves {
                for i in 0..<4 {
                    let y = CGFloat(i) * 2.4 + 3
                    pen.stroke(Path { p in
                        p.move(to: CGPoint(x: -50, y: y))
                        for x in stride(from: -50, to: 50, by: 20) {
                            p.addCurve(to: CGPoint(x: CGFloat(x + 20), y: y),
                                       control1: CGPoint(x: CGFloat(x + 6), y: y - 5),
                                       control2: CGPoint(x: CGFloat(x + 14), y: y + 5))
                        }
                    }, ink, 0.9)
                }
            } else {
                for i in 0..<28 {
                    let angle = CGFloat(i) * .pi / 14
                    let end: CGFloat = i.isMultiple(of: 2) ? 11 : 9
                    pen.stroke(Path { p in
                        p.move(to: CGPoint(x: 5 * cos(angle), y: 5 * sin(angle)))
                        p.addLine(to: CGPoint(x: end * cos(angle), y: end * sin(angle)))
                    }, colour, 0.6)
                }
            }
        case .illustration:
            if silhouette == .taperedRose, traits.shape == .oval {
                for i in 0..<8 {
                    var petal = context
                    petal.rotate(by: .degrees(Double(i) * 45))
                    petal.fill(Path(ellipseIn: CGRect(x: -3.2, y: -11, width: 6.4, height: 9)),
                               with: .color(i.isMultiple(of: 2) ? ink : colour))
                }
                pen.fill(Path(ellipseIn: CGRect(x: -2.5, y: -2.5, width: 5, height: 5)), colour)
                return
            }
            for side: CGFloat in [-1, 1] {
                var branch = context
                branch.scaleBy(x: side, y: 1)
                let leaf = LabelPen(context: branch)
                leaf.stroke(Path { $0.move(to: CGPoint(x: 0, y: 7)); $0.addLine(to: CGPoint(x: 10, y: -6)) }, colour, 0.6)
                for i in 0..<3 {
                    let x = CGFloat(i) * 3, y = 7 - CGFloat(i) * 4
                    leaf.fill(Path(ellipseIn: CGRect(x: x + 2, y: y - 2, width: 6, height: 2.5)), colour)
                    leaf.fill(Path(ellipseIn: CGRect(x: x, y: y - 6, width: 2.5, height: 5)), colour)
                }
            }
        }
    }
}
