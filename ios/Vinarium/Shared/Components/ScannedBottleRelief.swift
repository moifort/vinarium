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
            .black.opacity(0.42), .black.opacity(0.14), .white.opacity(0.16), .clear, .black.opacity(0.36),
        ])
        let glint = Path(ellipseIn: CGRect(x: -5, y: 53, width: 7, height: 33))
        for index in 0..<28 {
            fan.fill(facet, with: Self.horizontal(cuts, facet.boundingRect))
            fan.stroke(facet, with: .color(.black.opacity(0.25)), lineWidth: 0.5)
            fan.fill(glint, with: .color(.white.opacity(index.isMultiple(of: 3) ? 0.2 : 0.07)))
            fan.rotate(by: .degrees(360.0 / 28))
        }
    }

    /// Flutes round the barrel, closer to each other towards its edges.
    func drawRibs(_ count: Int, _ context: GraphicsContext) {
        let g = geometry, x = g.width / 2
        let gradient = Gradient(colors: [.black.opacity(0.32), .white.opacity(0.23), .clear, .black.opacity(0.18)])
        for index in -count..<count {
            let left = x + g.radius * sin(CGFloat(index) * .pi / CGFloat(count * 2))
            let right = x + g.radius * sin(CGFloat(index + 1) * .pi / CGFloat(count * 2))
            let rib = CGRect(x: left, y: g.shoulderEnd - 5, width: right - left, height: 283 - g.shoulderEnd)
            context.fill(Path(roundedRect: rib, cornerRadius: 2), with: Self.horizontal(gradient, rib))
        }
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

    private static func horizontal(_ gradient: Gradient, _ rect: CGRect) -> GraphicsContext.Shading {
        .linearGradient(gradient, startPoint: CGPoint(x: rect.minX, y: 0), endPoint: CGPoint(x: rect.maxX, y: 0))
    }
}
