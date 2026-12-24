import SwiftUI

extension BottleArtwork.ScannedBottle {
    func draw(text: BottleArtwork.LabelText, legible: Bool, context: GraphicsContext) {
        let g = geometry, profile = g.profile
        var inside = context
        inside.clip(to: profile.outline)
        let x = g.width / 2
        let body = liquid ?? glass
        // At the shoulder the coloured contents stop, revealing the tint of
        // the glass above. Both gradients follow the width at each height.
        let level = g.shoulderStart + (silhouette == .decanter || silhouette == .bourbon || silhouette == .taperedRose ? 12 : -6)
        let tint = Self.glaze(glass)
        let colour = Self.glaze(body)
        // Extend the colour beyond the sampled edges. Only the continuous
        // outline clips it, even where the shoulder widens by several pixels.
        let empty = liquid == nil ? profile.fullSlices : profile.slices(from: g.top, to: level + 1)
        for slice in empty {
            inside.fill(Path(slice.insetBy(dx: -g.radius, dy: 0)), with: Self.horizontal(tint, slice))
        }
        if liquid != nil {
            for slice in profile.slices(from: level, to: 300, tolerance: 0.25) {
                inside.fill(Path(slice.insetBy(dx: -g.radius, dy: 0)), with: Self.horizontal(colour, slice))
            }
            if glass != 0xFFFFFF {
                inside.fill(Path(g.bounds), with: .color(Color(hex: glass).opacity(0.24)))
            }
            let edge = profile.edges(at: level)
            let surface = CGRect(x: edge.left, y: level - 1.5, width: edge.right - edge.left, height: 3)
            inside.fill(Path(ellipseIn: surface), with: Self.horizontal(colour, surface))
            inside.stroke(Path(ellipseIn: surface), with: .color(.white.opacity(0.48)), lineWidth: 0.6)
        }

        let barrel = CGRect(x: x - g.radius, y: g.shoulderEnd, width: g.radius * 2, height: 296 - g.shoulderEnd)
        inside.fill(Path(g.bounds), with: .radialGradient(
            Gradient(colors: [Color(hex: LabelPen.shade(body, 1.7)).opacity(0.85), .clear]),
            center: CGPoint(x: x, y: 278), startRadius: 0, endRadius: g.radius * 1.4
        ))
        if silhouette == .decanter {
            if traits.ribbed != false { drawFan(inside) }
        } else if traits.ribbed == true || (silhouette == .faceted && traits.ribbed != false) {
            let count = silhouette == .faceted ? 5 : 12
            for index in -count..<count {
                let left = x + g.radius * sin(CGFloat(index) * .pi / CGFloat(count * 2))
                let right = x + g.radius * sin(CGFloat(index + 1) * .pi / CGFloat(count * 2))
                let rib = CGRect(x: left, y: barrel.minY - 5, width: right - left, height: barrel.height + 5)
                let gradient = Gradient(colors: [.black.opacity(0.32), .white.opacity(0.23), .clear, .black.opacity(0.18)])
                inside.fill(Path(roundedRect: rib, cornerRadius: 2), with: Self.horizontal(gradient, rib))
            }
        }
        if silhouette == .square || silhouette == .bourbon {
            for side: CGFloat in [-1, 1] {
                let edge = CGRect(x: x + side * g.radius * 0.82 - 7, y: g.shoulderStart,
                                  width: 14, height: 278 - g.shoulderStart)
                inside.fill(Path(edge), with: Self.horizontal(
                    Gradient(colors: [.black.opacity(0.33), .white.opacity(0.45), .clear, .black.opacity(0.24)]), edge
                ))
            }
        }
        let base = CGRect(x: barrel.minX, y: thickBase ? 278 : 288, width: barrel.width, height: 20)
        let foot = Self.glaze(thickBase ? glass : LabelPen.shade(body, 0.28))
        inside.fill(Path(base), with: Self.horizontal(foot, base))
        let heel = CGRect(x: base.minX, y: base.minY - 3, width: base.width, height: 7)
        inside.fill(Path(ellipseIn: heel), with: Self.horizontal(colour, heel))
        inside.stroke(Path(ellipseIn: heel), with: .color(.white.opacity(0.4)), lineWidth: 0.7)
        inside.stroke(Path { p in
            p.move(to: CGPoint(x: barrel.minX, y: 286))
            p.addQuadCurve(to: CGPoint(x: barrel.maxX, y: 286), control: CGPoint(x: x, y: 294))
        }, with: .color(.white.opacity(0.55)), lineWidth: 1)
        if silhouette == .taperedRose { drawPunt(inside) }
        if traits.embossed == true && silhouette != .swingTop { drawSeal(text, inside) }
        BottleGlass.light(profile: profile, clear: liquid != nil, in: inside)
        drawClosure(context, profile: profile)
        drawPaper(text, legible: legible, context: inside)
    }

    private static func glaze(_ rgb: UInt32) -> Gradient {
        let stops: [(CGFloat, Double)] = [
            (0, 0.18), (0.04, 0.98), (0.08, 0.41), (0.18, 1.12), (0.34, 0.9),
            (0.56, 1), (0.86, 0.7), (0.93, 0.28), (0.97, 0.92), (1, 0.22),
        ]
        return Gradient(stops: stops.map { .init(color: Color(hex: LabelPen.shade(rgb, $0.1)), location: $0.0) })
    }

    static func horizontal(_ gradient: Gradient, _ rect: CGRect) -> GraphicsContext.Shading {
        .linearGradient(gradient, startPoint: CGPoint(x: rect.minX, y: 0), endPoint: CGPoint(x: rect.maxX, y: 0))
    }

    private func drawClosure(_ context: GraphicsContext, profile: BottleGlass.Profile) {
        let g = geometry
        let x = g.width / 2, n = g.neck, y = g.top
        let gold = Self.glaze(0xE2B965)
        let shade = Self.glaze(cap)
        func ring(_ w: CGFloat, _ top: CGFloat, _ height: CGFloat, _ gradient: Gradient) {
            let rect = CGRect(x: x - w, y: top, width: w * 2, height: height)
            context.fill(Path(roundedRect: rect, cornerRadius: min(height / 2, 1.6)), with: Self.horizontal(gradient, rect))
            context.fill(Path(CGRect(x: rect.minX + 1, y: top + 0.5, width: rect.width - 2, height: 0.6)), with: .color(.white.opacity(0.44)))
        }
        func stroke(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ c: Color, _ w: CGFloat) {
            context.stroke(Path { $0.move(to: CGPoint(x: x1, y: y1)); $0.addLine(to: CGPoint(x: x2, y: y2)) },
                           with: .color(c), lineWidth: w)
        }
        let observed = proportions.capsuleHeight.map { $0 * g.bounds.height / 100 }
        func height(_ fallback: CGFloat, minimum: CGFloat = 12) -> CGFloat {
            min(g.shoulderStart - y - 5, max(minimum, observed ?? fallback))
        }
        switch closure {
        case .swing:
            let h = min(23, height(14))
            ring(n + 1, y + h, 3, Self.glaze(0xB52022))
            ring(n + 1, y, h, shade)
            drawWire(context, height: h)
        case .stopper:
            let h = height(31, minimum: 20)
            let w = n * 1.41
            let stop = Path { p in
                p.addLines([CGPoint(x: x - w, y: y + h * 0.4), CGPoint(x: x - n, y: y + h),
                            CGPoint(x: x + n, y: y + h), CGPoint(x: x + w, y: y + h * 0.4)])
                p.closeSubpath()
            }
            context.fill(stop, with: Self.horizontal(shade, stop.boundingRect))
            ring(w, y, h * 0.48, shade)
            ring(n + 4, y + h - 4, 8, shade)
            if silhouette == .decanter {
                ring(n, y + h + 4, max(1, g.shoulderStart - y - h - 12), shade)
            }
        case .wood, .cork, .cage:
            let h = height(silhouette == .bourbon ? 24 : 16)
            ring(n + 2, y + h - 2, 7, Self.glaze(glass))
            ring(n + 2, y, h, shade)
            for i in -12...12 {
                let dx = x + n * CGFloat(i) / 12
                stroke(dx, y + 1, dx + 0.3, y + h - 1, .black.opacity(0.23), i.isMultiple(of: 3) ? 0.8 : 0.4)
            }
            if closure == .cage {
                for side: CGFloat in [-1, 0, 1] {
                    stroke(x + side * n * 0.73, y, x + side * n, y + h + 5, Color(hex: 0xE9BC72), 1.1)
                }
                ring(n + 2, y + h + 4, 2, gold)
            }
        case .crown:
            let h = min(16, height(10, minimum: 7))
            ring(n + 1, y + h - 1, 7, Self.glaze(glass))
            ring(n + 2, y, h, shade)
            for i in -6...6 {
                let offset = n * sin(CGFloat(i) * 0.25)
                stroke(x + offset, y + 4, x + offset * 1.12, y + h, .black.opacity(0.54), 1.5)
            }
        case .foil:
            var foil = context
            let bottom = min(g.shoulderEnd - 4, y + max(30, observed ?? 104))
            foil.clip(to: profile.outline)
            for slice in profile.slices(from: y, to: bottom) {
                foil.fill(Path(slice), with: Self.horizontal(shade, slice))
            }
            for i in 0..<38 {
                let dx = x - n + CGFloat(i * 7 % 23) * n / 12
                let dy = y + CGFloat(i) * (bottom - y - 12) / 38
                stroke(dx, dy, dx + 2.3, dy + 8, .white.opacity(0.18), 0.62)
            }
            let edge = profile.edges(at: bottom)
            let band = Path { p in
                p.addLines([CGPoint(x: edge.left, y: bottom - 16), CGPoint(x: x, y: bottom - 8), CGPoint(x: edge.right, y: bottom - 16),
                            CGPoint(x: edge.right, y: bottom), CGPoint(x: x, y: bottom + 7), CGPoint(x: edge.left, y: bottom)])
                p.closeSubpath()
            }
            foil.fill(band, with: Self.horizontal(gold, band.boundingRect))
            if let contour = g.contour {
                BottleGlass.ridges(contour, profile: profile, in: foil)
            } else {
                ring(n + 1, y, 11, shade)
            }
        case .capsule, .screw, .wax:
            let standard: CGFloat = switch silhouette {
            case .clavelin, .taperedRose: 68
            case .flute, .alsace, .mosel: 60
            default: 46
            }
            let fallback = g.contour.map { $0.capsule(on: g.bounds.height) } ?? standard
            let h = height(closure == .screw ? min(fallback, 58) : fallback, minimum: 18)
            // The foil hugs the neck, which already widens under it.
            let foot = profile.edges(at: y + h - 3)
            let hem = g.contour == nil ? n : (foot.right - foot.left) / 2
            if let contour = g.contour {
                var foil = context
                foil.clip(to: profile.outline)
                for slice in profile.slices(from: y, to: y + h) {
                    foil.fill(Path(slice), with: Self.horizontal(shade, slice))
                }
                BottleGlass.ridges(contour, profile: profile, in: foil)
            } else {
                ring(n, y, h, shade)
                ring(n + 1, y, 9, shade)
            }
            if closure == .wax {
                let drops = silhouette == .clavelin ? [4, 5, 6, 5, 4, 5, 4] : [4, 7, 13, 6, 8, 4, 6]
                for (i, drop) in drops.enumerated() {
                    let rect = CGRect(x: x - hem + CGFloat(i) * hem / 3.5, y: y + h - 4, width: hem / 3.5 + 0.2, height: CGFloat(drop))
                    context.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: Self.horizontal(shade, CGRect(x: x - hem, y: y, width: 2 * hem, height: h)))
                }
            } else {
                ring(hem, y + h - 3, 1.6, gold)
                if closure == .screw {
                    for i in 0...2 { ring(n, y + 10 + CGFloat(i) * 3, 2, shade) }
                }
            }
        }
        if let band = traits.neckBandColor {
            let top = g.shoulderStart - 17
            let edge = profile.edges(at: top)
            let half = (edge.right - edge.left) / 2
            ring(half + 0.4, top, 15, Self.glaze(band))
            ring(half, top + 12, 1.4, gold)
            if silhouette == .bourbon, closure == .wood {
                let strip = CGRect(x: x - n * 0.34, y: y, width: n * 0.68, height: top - y)
                context.fill(Path(strip), with: Self.horizontal(Self.glaze(band), strip))
                stroke(x, y + 4, x, top - 4, Color(hex: 0xD5A952).opacity(0.65), 0.8)
            }
            if closure == .cage {
                let seal = Path(ellipseIn: CGRect(x: x - 10, y: top - 3, width: 20, height: 20))
                context.fill(seal, with: .color(Color(hex: band)))
                context.stroke(seal, with: .color(Color(hex: 0xE2B965)), lineWidth: 1)
                LabelPen(context: context).star(x, top + 7, 6, Color(hex: 0xE2B965))
            }
        }
    }
}
