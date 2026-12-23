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

    func drawPaper(_ text: BottleArtwork.LabelText, legible: Bool, context: GraphicsContext) {
        let photo = labelPhoto.flatMap { UIImage(data: $0) }
        let rect = photo.map { fittedLabel($0.size) } ?? label
        guard rect.width > 0, rect.height > 0 else { return }
        let paper = outline(rect)
        let direct = traits.directPrint == true
        let medallion = traits.shape == .oval
        // The narrowest collar and a full wrap use the same artwork.
        let unit = min(1, min(rect.width, rect.height) / 82)
        let ink = Color(hex: traits.ink)
        let ornament = Color(hex: traits.accent ?? traits.ink)
        let silver = traits.accent.map { rgb in
            let channels = [rgb >> 16, rgb >> 8 & 255, rgb & 255]
            return channels.allSatisfy { $0 > 115 && abs(Int($0) - Int(channels[0])) < 22 }
        } ?? false
        let metal: [UInt32] = silver
            ? [0x686D73, 0xC6C9CD, 0xFFFFFF, 0x949DA9, 0xECF2F9, 0x777F88]
            : [0x895625, 0xD6A552, 0xFFEBB9, 0xB5792D, 0xFFDE92, 0xA46A20]
        let foil = Gradient(colors: metal.map { Color(hex: $0) })
        let accent: GraphicsContext.Shading = traits.metallic ? Self.horizontal(foil, rect) : .color(ornament)
        let surface = Gradient(stops: [
            .init(color: Color(hex: LabelPen.shade(traits.paper, 0.62)), location: 0),
            .init(color: Color(hex: traits.paper), location: 0.21),
            .init(color: Color(hex: traits.paper), location: 0.72),
            .init(color: Color(hex: LabelPen.shade(traits.paper, 0.56)), location: 1),
        ])
        if silhouette == .swingTop, traits.embossed == true {
            drawMouldedName(text, below: rect, context: context)
        }
        if !direct {
            if medallion, silhouette == .decanter {
                let rim = Path(ellipseIn: rect.insetBy(dx: -4 * unit, dy: -4 * unit))
                context.fill(rim, with: .color(.black.opacity(0.35)))
                context.stroke(rim, with: Self.horizontal(foil, rect), lineWidth: 1.4 * unit)
            }
            context.fill(paper, with: Self.horizontal(surface, rect))
        }
        var print = context
        print.clip(to: paper)
        if let photo {
            print.draw(Image(uiImage: photo), in: rect)
            // The ink is already on the paper. Keep just the falloff at the
            // sides of the bottle and the existing rim around a medallion.
            let wrap = Gradient(stops: [
                .init(color: .black.opacity(0.26), location: 0),
                .init(color: .clear, location: 0.19),
                .init(color: .clear, location: 0.76),
                .init(color: .black.opacity(0.32), location: 1),
            ])
            print.fill(paper, with: Self.horizontal(wrap, rect))
            return
        }
        if traits.frame {
            for inset: CGFloat in [3, 4.6] {
                let d = inset * unit
                print.stroke(outline(rect.insetBy(dx: d, dy: d)), with: accent, lineWidth: (inset == 3 ? 0.9 : 0.35) * unit)
            }
        }
        let pen = LabelPen(context: print)
        let x = rect.midX
        let h = rect.height
        let width = (rect.width - (traits.frame ? 13 : 7) * unit) * (medallion ? 0.93 : 1)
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
        let detail = [text.kind, text.appellation, text.classification].compactMap { $0 }
            .first { !$0.isEmpty && !name.localizedCaseInsensitiveContains($0) }
        let motif = traits.metallic ? Color(hex: metal[1]) : ornament
        if isVertical, h > rect.width * 1.6 {
            drawVertical(name, face: face, in: rect, ink: ink, seal: ornament, context: print)
            return
        }
        if medallion, silhouette == .taperedRose, traits.emblem != .none, !traits.band,
           traits.capitals, (2...12).contains(name.count), (0.8...1.25).contains(rect.width / h) {
            drawRoundel(name, detail: detail, vintage: text.vintage, face: face,
                        in: rect, ink: ink, accent: motif, context: print)
            return
        }
        if medallion, silhouette == .decanter, !traits.band,
           let grade = text.name.split(separator: " ").last,
           ["VS", "VSOP", "XO", "XXO"].contains(grade.uppercased().replacingOccurrences(of: ".", with: "")) {
            let prefix = text.name[..<grade.startIndex].trimmingCharacters(in: .whitespaces)
            let house = prefix.isEmpty ? text.producer : prefix
            drawCartouche(house: house, grade: String(grade), detail: detail, face: face,
                           in: rect, ink: ink, accent: motif, context: print)
            return
        }
        let prominent = traits.typeface == .blackletter || traits.typeface == .script
        let titleSize = min(width * (legible ? 0.34 : 0.28), h * (prominent ? 0.30 : 0.21))
        // Keep short names together and reserve a separate area for the motif
        // above longer names. On two lines the ascenders start at 0.34 h.
        let (lines, measured) = pen.wrap(name, face, from: titleSize, to: titleSize * 0.66,
                                         width: width, lines: name.count <= 10 ? 1 : 2)
        let size = lines.count == 1 ? measured : min(measured, h * 0.145)
        let center = rect.midY + (traits.emblem == .none ? -0.035 : 0.04) * h
        // Keep descenders clear of the lower band, even for a two-line title.
        let lastBaseline = rect.minY + 0.67 * h - size * 0.22
        let titleY = min(center + size * (lines.count == 1 ? 0.33 : -0.17),
                         lastBaseline - CGFloat(lines.count - 1) * size)
        if traits.emblem != .none {
            var c = print
            c.translateBy(x: x, y: rect.minY + h * (lines.count == 1 ? 0.245 : 0.208))
            let scale = min(h / (lines.count == 1 ? 82 : 115), width / (medallion ? 56 : 40))
            c.scaleBy(x: scale, y: scale)
            drawEmblem(c, colour: motif, ink: ink)
        } else if let producer = text.producer, !producer.isEmpty, !name.localizedCaseInsensitiveContains(producer) {
            pen.write(producer.uppercased(), .copperplateBold, h * 0.068, ink, tracking: 0.6,
                      x: x, y: rect.minY + h * 0.22, maxWidth: width * (medallion ? 0.65 : 0.84))
        }
        for (index, line) in lines.enumerated() {
            pen.write(line, face, size, ink, tracking: direct && traits.capitals ? size * 0.08 : 0,
                      x: x, y: titleY + CGFloat(index) * size, maxWidth: width)
        }
        let bandY = rect.minY + h * 0.75
        let stripLabel = direct && traits.band && silhouette == .bourbon
        if stripLabel {
            // Only the small strip below the silk-screened name is paper.
            let strip = CGRect(x: rect.minX, y: bandY - h * 0.05, width: rect.width * 0.74, height: h * 0.24)
            print.fill(Path(strip), with: Self.horizontal(surface, strip))
            print.fill(Path(CGRect(x: strip.minX, y: strip.minY, width: strip.width, height: strip.height * 0.21)), with: accent)
            let stripInk = Self.contrastingInk(on: traits.paper)
            if let detail {
                pen.write(detail.uppercased(), .copperplateBold, h * 0.08, stripInk, tracking: unit * 0.7,
                          x: strip.midX, y: strip.midY + h * 0.04, maxWidth: strip.width * 0.9)
            }
        } else if traits.band {
            let band = CGRect(x: rect.minX, y: bandY - h * 0.063, width: rect.width, height: h * 0.126)
            print.fill(Path(band), with: .color(ornament))
        }
        if let detail, !stripLabel {
            let detailInk = traits.band ? Self.contrastingInk(on: traits.accent ?? traits.ink) : ink
            pen.write(detail.uppercased(), .copperplateBold, h * 0.069, detailInk, tracking: 0.7 * unit,
                      x: x, y: bandY + 0.022 * h, maxWidth: width * (medallion ? 0.66 : 0.79))
        }
        if let vintage = text.vintage {
            pen.write(String(vintage), .baskervilleBold, h * 0.086, ink, x: stripLabel ? x + rect.width * 0.36 : x,
                      y: rect.minY + h * 0.889, maxWidth: width * (stripLabel ? 0.2 : 0.45))
        } else if silhouette == .clavelin, let producer = text.producer, traits.emblem != .none {
            pen.write(producer, .snellRoundhand, h * 0.1, motif, x: x + width * 0.25,
                      y: rect.minY + h * 0.88, maxWidth: width * 0.34)
        }
    }

    /// Keep the lettering at its photographed proportions even when the
    /// estimated placement was constrained by the shoulder or the heel.
    private func fittedLabel(_ size: CGSize) -> CGRect {
        let bounds = label
        guard size.width > 0, size.height > 0 else { return bounds }
        let scale = min(bounds.width / size.width, bounds.height / size.height)
        let width = size.width * scale
        let height = size.height * scale
        return CGRect(x: bounds.midX - width / 2, y: bounds.midY - height / 2, width: width, height: height)
    }

    private static func contrastingInk(on rgb: UInt32) -> Color {
        let luma = (rgb >> 16) * 299 + ((rgb >> 8) & 255) * 587 + (rgb & 255) * 114
        return luma > 148_000 ? .black : .white
    }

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
    private func drawMouldedName(_ text: BottleArtwork.LabelText, below rect: CGRect, context: GraphicsContext) {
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

    private func outline(_ r: CGRect) -> Path {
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
        case .square, .landscape, .portrait:
            return Path { p in
                p.move(to: CGPoint(x: r.minX, y: r.minY))
                let bend = min(2, r.height * 0.04)
                p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.minY + bend * 1.5))
                p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - bend))
                p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - bend), control: CGPoint(x: r.midX, y: r.maxY + bend))
                p.closeSubpath()
            }
        case .oval: return Path(ellipseIn: r)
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
