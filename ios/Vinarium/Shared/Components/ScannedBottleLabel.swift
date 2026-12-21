import SwiftUI

extension BottleArtwork.ScannedBottle {
    func drawPaper(_ text: BottleArtwork.LabelText, legible: Bool, context: GraphicsContext) {
        let rect = label
        let paper = outline(rect)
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
        context.fill(paper, with: Self.horizontal(surface, rect))
        var print = context
        print.clip(to: paper)
        if traits.frame {
            for inset: CGFloat in [3, 4.6] {
                print.stroke(outline(rect.insetBy(dx: inset, dy: inset)), with: accent, lineWidth: inset == 3 ? 0.9 : 0.35)
            }
        }
        let pen = LabelPen(context: print)
        let x = rect.midX
        let h = rect.height
        let width = rect.width - (traits.frame ? 13 : 7)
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
        let detail = text.kind ?? text.appellation ?? text.classification
        let titleSize = min(width * (legible ? 0.29 : 0.22), h * 0.18)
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
            let scale = min(h / (lines.count == 1 ? 82 : 115), width / 40)
            c.scaleBy(x: scale, y: scale)
            drawEmblem(c, colour: traits.metallic ? Color(hex: metal[1]) : ornament, ink: ink)
        } else if let producer = text.producer, !producer.isEmpty, !name.localizedCaseInsensitiveContains(producer) {
            pen.write(producer.uppercased(), .copperplateBold, h * 0.068, ink, tracking: 0.6,
                      x: x, y: rect.minY + h * 0.22, maxWidth: width * 0.84)
        }
        for (index, line) in lines.enumerated() {
            pen.write(line, face, size, ink, x: x, y: titleY + CGFloat(index) * size, maxWidth: width)
        }
        let bandY = rect.minY + h * 0.75
        if traits.band {
            let band = CGRect(x: rect.minX, y: bandY - h * 0.063, width: rect.width, height: h * 0.126)
            print.fill(Path(band), with: .color(ornament))
        }
        if let detail, !detail.isEmpty, !name.localizedCaseInsensitiveContains(detail) {
            let detailInk: Color
            if traits.band {
                let rgb = traits.accent ?? traits.ink
                let luma = (rgb >> 16) * 299 + ((rgb >> 8) & 255) * 587 + (rgb & 255) * 114
                detailInk = luma > 148_000 ? .black : .white
            } else {
                detailInk = ink
            }
            pen.write(detail.uppercased(), .copperplateBold, h * 0.069, detailInk, tracking: 0.7,
                      x: x, y: bandY + 0.022 * h, maxWidth: width * 0.79)
        }
        if let vintage = text.vintage {
            pen.write(String(vintage), .baskervilleBold, h * 0.086, ink, x: x, y: rect.minY + h * 0.889, maxWidth: width * 0.45)
        }
    }

    private func outline(_ r: CGRect) -> Path {
        switch traits.shape {
        case .square, .landscape, .portrait:
            return Path { p in
                p.move(to: CGPoint(x: r.minX, y: r.minY))
                p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.minY + 3))
                p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - 2))
                p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - 2), control: CGPoint(x: r.midX, y: r.maxY + 2))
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
