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
        let level = g.shoulderStart - 6
        let tint = Self.glaze(glass)
        let colour = Self.glaze(body)
        for slice in profile.fullSlices {
            inside.fill(Path(slice), with: Self.horizontal(tint, slice))
        }
        if liquid != nil {
            for slice in profile.slices(from: level, to: 300) {
                inside.fill(Path(slice), with: Self.horizontal(colour, slice))
            }
            if glass != 0xFFFFFF {
                inside.fill(Path(g.bounds), with: .color(Color(hex: glass).opacity(0.24)))
            }
            let surface = CGRect(x: x - g.neck, y: level - 1.5, width: g.neck * 2, height: 3)
            inside.fill(Path(ellipseIn: surface), with: Self.horizontal(colour, surface))
            inside.stroke(Path(ellipseIn: surface), with: .color(.white.opacity(0.48)), lineWidth: 0.6)
        }

        let barrel = CGRect(x: x - g.radius, y: g.shoulderEnd, width: g.radius * 2, height: 296 - g.shoulderEnd)
        inside.fill(Path(barrel), with: .radialGradient(
            Gradient(colors: [Color(hex: LabelPen.shade(body, 1.7)).opacity(0.85), .clear]),
            center: CGPoint(x: x, y: 278), startRadius: 0, endRadius: g.radius * 1.4
        ))
        if traits.ribbed == true {
            for index in -12..<12 {
                let left = x + g.radius * sin(CGFloat(index) * .pi / 24)
                let right = x + g.radius * sin(CGFloat(index + 1) * .pi / 24)
                let rib = CGRect(x: left, y: barrel.minY - 5, width: right - left, height: barrel.height + 5)
                let gradient = Gradient(colors: [.black.opacity(0.32), .white.opacity(0.23), .clear, .black.opacity(0.18)])
                inside.fill(Path(roundedRect: rib, cornerRadius: 2), with: Self.horizontal(gradient, rib))
            }
        }
        if silhouette == .square {
            for side: CGFloat in [-1, 1] {
                let edge = CGRect(x: x + side * g.radius * 0.82 - 7, y: barrel.minY - 4, width: 14, height: barrel.height)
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
        BottleGlass.light(profile: profile, clear: liquid != nil, in: inside)
        drawClosure(context)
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

    private func drawClosure(_ context: GraphicsContext) {
        let g = geometry
        let x = g.width / 2, n = g.neck, y = g.profile.top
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
        let length = min(g.shoulderStart - y - 6, silhouette == .flute ? 60 : 46)
        switch closure {
        case .wood, .cork, .cage:
            ring(n + 2, y + 14, 7, Self.glaze(glass))
            ring(n + 2, y, 16, shade)
            for i in -12...12 {
                let dx = x + n * CGFloat(i) / 12
                stroke(dx, y + 1, dx + 0.3, y + 15, .black.opacity(0.23), i.isMultiple(of: 3) ? 0.8 : 0.4)
            }
            if closure == .cage {
                for side: CGFloat in [-1, 0, 1] {
                    stroke(x + side * n * 0.73, y, x + side * n, y + 21, Color(hex: 0xE9BC72), 1.1)
                }
                ring(n + 2, y + 20, 2, gold)
            }
        case .crown:
            ring(n + 1, y + 9, 7, Self.glaze(glass))
            ring(n + 2, y, 10, shade)
            for i in -6...6 {
                let offset = n * sin(CGFloat(i) * 0.25)
                stroke(x + offset, y + 4, x + offset * 1.12, y + 10, .black.opacity(0.54), 1.5)
            }
        case .foil:
            var foil = context
            foil.clip(to: g.profile.outline)
            for slice in g.profile.slices(from: y, to: 112) {
                foil.fill(Path(slice), with: Self.horizontal(shade, slice))
            }
            for i in 0..<38 {
                let dx = x - n + CGFloat(i * 7 % 23) * n / 12
                let dy = y + CGFloat(i) * 2.2
                stroke(dx, dy, dx + 2.3, dy + 8, .white.opacity(0.18), 0.62)
            }
            let edge = g.profile.edges(at: 112)
            let band = Path { p in
                p.addLines([CGPoint(x: edge.left, y: 96), CGPoint(x: x, y: 104), CGPoint(x: edge.right, y: 96),
                            CGPoint(x: edge.right, y: 112), CGPoint(x: x, y: 119), CGPoint(x: edge.left, y: 112)])
                p.closeSubpath()
            }
            foil.fill(band, with: Self.horizontal(gold, band.boundingRect))
            ring(n + 1, y, 11, shade)
        case .capsule, .screw, .wax:
            let h = closure == .screw ? min(length, 28) : length
            ring(n, y, h, shade)
            ring(n + 1, y, 9, shade)
            if closure == .wax {
                let drops = [4, 7, 13, 6, 8, 4, 6]
                for (i, drop) in drops.enumerated() {
                    let rect = CGRect(x: x - n + CGFloat(i) * n / 3.5, y: y + h - 4, width: n / 3.5 + 0.2, height: CGFloat(drop))
                    context.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: Self.horizontal(shade, CGRect(x: x - n, y: y, width: 2 * n, height: h)))
                }
            } else {
                ring(n, y + h - 3, 1.6, gold)
                if closure == .screw {
                    for i in 0...2 { ring(n, y + 10 + CGFloat(i) * 3, 2, shade) }
                }
            }
        }
        if let band = traits.neckBandColor {
            let top = g.shoulderStart - 17
            ring(n + 0.4, top, 15, Self.glaze(band))
            ring(n, top + 12, 1.4, gold)
            if closure == .cage {
                let seal = Path(ellipseIn: CGRect(x: x - 10, y: top - 3, width: 20, height: 20))
                context.fill(seal, with: .color(Color(hex: band)))
                context.stroke(seal, with: .color(Color(hex: 0xE2B965)), lineWidth: 1)
                LabelPen(context: context).star(x, top + 7, 6, Color(hex: 0xE2B965))
            }
        }
    }
}
