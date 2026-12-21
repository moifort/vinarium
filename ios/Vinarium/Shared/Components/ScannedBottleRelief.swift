import SwiftUI

extension BottleArtwork.ScannedBottle {
    /// Facets radiate from the central cartouche. Paint and rotate each facet
    /// inside the silhouette, leaving the cut glass at the heel transparent.
    func drawFan(_ context: GraphicsContext) {
        let g = geometry
        var fan = context
        let center = (g.labelTop + g.labelBottom) / 2
        fan.clip(to: Path(CGRect(x: 0, y: g.shoulderStart, width: g.width, height: 278 - g.shoulderStart)))
        fan.translateBy(x: g.width / 2, y: center)
        fan.scaleBy(x: g.radius / 96, y: (center - g.shoulderStart) / 110)
        let facet = Path { p in
            p.move(to: CGPoint(x: -3, y: 38))
            p.addQuadCurve(to: CGPoint(x: -14, y: 142), control: CGPoint(x: -11, y: 78))
            p.addLine(to: CGPoint(x: 14, y: 142))
            p.addQuadCurve(to: CGPoint(x: 3, y: 38), control: CGPoint(x: 11, y: 78))
            p.closeSubpath()
        }
        let cuts = Gradient(colors: [
            .black.opacity(0.65), .black.opacity(0.26), .white.opacity(0.37), .clear, .black.opacity(0.6),
        ])
        let glint = Path(ellipseIn: CGRect(x: -5, y: 53, width: 7, height: 33))
        for index in 0..<28 {
            fan.fill(facet, with: Self.horizontal(cuts, facet.boundingRect))
            fan.stroke(facet, with: .color(.black.opacity(0.25)), lineWidth: 0.9)
            fan.fill(glint, with: .color(.white.opacity(index.isMultiple(of: 3) ? 0.62 : 0.28)))
            fan.rotate(by: .degrees(360.0 / 28))
        }
    }

    /// The arched punt of the clear Provençal bottle is visible through the wine.
    func drawPunt(_ context: GraphicsContext) {
        let g = geometry
        var inside = context
        inside.translateBy(x: g.width / 2, y: g.labelBottom)
        inside.scaleBy(x: g.radius / 56, y: 1)
        let arch = Path { p in
            p.move(to: CGPoint(x: -50, y: 37))
            p.addCurve(to: CGPoint(x: 0, y: 2), control1: CGPoint(x: -23, y: 39), control2: CGPoint(x: -34, y: 2))
            p.addCurve(to: CGPoint(x: 50, y: 37), control1: CGPoint(x: 34, y: 2), control2: CGPoint(x: 23, y: 39))
        }
        let edges = Gradient(colors: [
            .black.opacity(0.85), .white.opacity(0.84), .black.opacity(0.66), .white.opacity(0.53),
            .white.opacity(0.35), .black.opacity(0.57), .white.opacity(0.86), .black.opacity(0.85),
        ])
        inside.fill(arch, with: Self.horizontal(edges, arch.boundingRect))
        inside.stroke(arch, with: .color(.black.opacity(0.58)), lineWidth: 2.4)
        inside.translateBy(x: 0, y: 2.2)
        inside.stroke(arch, with: .color(.white.opacity(0.84)), lineWidth: 1.4)
    }

    /// Molded glass has the colour of the body. The relief is the offset
    /// highlight on the two rims and on each letter, never an opaque sticker.
    func drawSeal(_ text: BottleArtwork.LabelText, _ context: GraphicsContext) {
        let g = geometry
        let height = min(36, label.minY - g.shoulderStart - 12, g.radius * 0.72)
        guard height > 12 else { return }
        let width = height * 1.54
        let y = min(label.minY - height / 2 - 4, g.shoulderEnd - height * 0.26)
        let seal = CGRect(x: (g.width - width) / 2, y: y - height / 2, width: width, height: height)
        context.fill(Path(ellipseIn: seal), with: .color(.black.opacity(0.2)))
        let pen = LabelPen(context: context)
        let title = text.appellation ?? text.producer ?? text.name
        for offset: CGFloat in [0.8, 0] {
            let colour = offset == 0 ? Color.black.opacity(0.75) : Color.white.opacity(0.56)
            let border = seal.offsetBy(dx: 0, dy: offset)
            context.stroke(Path(ellipseIn: border), with: .color(colour), lineWidth: 1.4)
            context.stroke(Path(ellipseIn: border.insetBy(dx: 3, dy: 3)), with: .color(colour), lineWidth: 0.6)
            pen.write(title.uppercased(), .copperplateBold, height * 0.21, colour, tracking: 0.4,
                      x: seal.midX, y: border.midY + height * 0.07, maxWidth: width * 0.8)
        }
    }

    /// The wire bail sits outside the neck, so it must be drawn without the
    /// glass clip and within the canvas for narrow, partially observed bottles.
    func drawWire(_ context: GraphicsContext, height: CGFloat) {
        let g = geometry
        let reach = min(g.neck * 1.85, g.width / 2 - 5)
        let length = min(g.shoulderStart - g.top - 3, height + 51)
        for side: CGFloat in [-1, 1] {
            var wire = context
            wire.translateBy(x: g.width / 2, y: g.top)
            wire.scaleBy(x: side * reach / 30, y: length / 65)
            let bail = Path { p in
                p.move(to: CGPoint(x: 14, y: 7))
                p.addQuadCurve(to: CGPoint(x: 22, y: 14), control: CGPoint(x: 20, y: 6))
                p.addCurve(to: CGPoint(x: 23, y: 64), control1: CGPoint(x: 29, y: 42), control2: CGPoint(x: 35, y: 63))
                p.addLine(to: CGPoint(x: 20, y: 50))
                p.addQuadCurve(to: CGPoint(x: 12, y: 45), control: CGPoint(x: 18, y: 43))
                p.addLine(to: CGPoint(x: 24, y: 45))
                p.addQuadCurve(to: CGPoint(x: 23, y: 64), control: CGPoint(x: 30, y: 44))
            }
            wire.stroke(bail, with: .color(.black.opacity(0.92)), lineWidth: 3.4)
            wire.stroke(bail, with: .color(Color(hex: 0xC2BDB3)), lineWidth: 1.9)
            wire.translateBy(x: -0.5, y: -0.4)
            wire.stroke(bail, with: .color(.white), lineWidth: 0.72)
        }
    }
}
