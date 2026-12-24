import SwiftUI

/// The round glass of a drawn bottle, shared by `BottleArtwork` and the turning
/// bottle of an empty cellar. A bottle is a cylinder that narrows at the shoulder:
/// the glass and the capsule are shaded slice by slice across their own width, so
/// the neck and the shoulder turn as the body does; the reflection is a narrow band
/// that follows the silhouette, wider where the shoulder faces the light, and the
/// sides darken along the outline. The board draws the same light.
enum BottleGlass {
    /// Fills the outline from `top` to `bottom` with a gradient that runs across
    /// the glass's width at each height, not across the whole drawing.
    static func fill(
        _ gradient: Gradient,
        shape: BottleArtwork.Shape,
        from top: CGFloat = 0,
        to bottom: CGFloat = 300,
        in context: GraphicsContext
    ) {
        let profile = shape.profile
        var context = context
        context.clip(to: profile.outline)
        let slices = (top == 0 && bottom == 300)
            ? profile.fullSlices
            : (top == 0 && bottom == shape.capsuleHeight ? profile.capsuleSlices : profile.slices(from: top, to: bottom))
        for slice in slices {
            context.fill(Path(slice), with: .linearGradient(
                gradient,
                startPoint: CGPoint(x: slice.minX, y: 0),
                endPoint: CGPoint(x: slice.maxX, y: 0)
            ))
        }
    }

    /// The light over the glass, label included: the sides in shadow, a narrow
    /// reflection, a finer one beside it and a glint along the far edge. Quieter on
    /// dark glass, where it would read as stripes, and less shadow on clear glass.
    static func light(shape: BottleArtwork.Shape, clear: Bool, in context: GraphicsContext) {
        light(profile: shape.profile, clear: clear, in: context)
    }

    static func light(profile: Profile, clear: Bool, in context: GraphicsContext) {
        var inside = context
        inside.clip(to: profile.outline)

        let shadow: CGFloat = clear ? 0.5 : 1
        for (edgePath, opacity, width) in [(profile.leftEdge, 0.5, 8.0), (profile.rightEdge, 0.65, 11.0)] {
            var edge = inside
            edge.addFilter(.blur(radius: 2.5))
            edge.stroke(
                edgePath,
                with: .color(.black.opacity(opacity * shadow)),
                lineWidth: width
            )
        }

        let strength = clear ? 1 : 2 / 3.0
        let shine = Gradient(stops: [
            .init(color: .white.opacity(0.55 * strength), location: 0),
            .init(color: .white.opacity(0.7 * strength), location: 0.45),
            .init(color: .white.opacity(0.4 * strength), location: 0.85),
            .init(color: .white.opacity(0), location: 1),
        ])
        let top = profile.top, bottom = profile.bottom
        for (band, opacity) in profile.reflectionBands {
            var reflection = inside
            reflection.opacity = opacity
            reflection.addFilter(.blur(radius: 0.9))
            reflection.fill(band, with: .linearGradient(
                shine,
                startPoint: CGPoint(x: 0, y: top),
                endPoint: CGPoint(x: 0, y: bottom)
            ))
        }
    }

    /// What the foil shows of the ring of glass under it (of the cork and the wire on a
    /// Champagne): a line of shade under a line of light at each ridge.
    static func ridges(_ contour: BottleContour, profile: Profile, in context: GraphicsContext) {
        for ridge in contour.ridges {
            let y = profile.top + ridge
            let (left, right) = profile.edges(at: y)
            context.fill(Path(CGRect(x: left, y: y, width: right - left, height: 0.8)), with: .color(.black.opacity(0.22)))
            context.fill(Path(CGRect(x: left, y: y - 1, width: right - left, height: 0.7)), with: .color(.white.opacity(0.25)))
        }
    }

    /// The hollow under the foot, seen through clear glass.
    static func punt(profile: Profile, in context: GraphicsContext) {
        let foot = profile.bottom
        let (left, right) = profile.edges(at: foot - 10)
        let x = (left + right) / 2, half = (right - left) / 2 - 3
        let arch = Path { p in
            p.move(to: CGPoint(x: x - half, y: foot - 3))
            p.addCurve(to: CGPoint(x: x, y: foot - 27), control1: CGPoint(x: x - half * 0.62, y: foot - 6), control2: CGPoint(x: x - half * 0.55, y: foot - 26))
            p.addCurve(to: CGPoint(x: x + half, y: foot - 3), control1: CGPoint(x: x + half * 0.55, y: foot - 26), control2: CGPoint(x: x + half * 0.62, y: foot - 6))
            p.closeSubpath()
        }
        context.fill(arch, with: .color(.white.opacity(0.18)))
        context.stroke(arch, with: .color(.black.opacity(0.16)), lineWidth: 0.6)
    }

    enum Side { case left, right }

    /// The glass's edges at every half unit of height, read from the outline, with
    /// its slices, side edges and reflection bands precomputed once per shape.
    struct Profile: Sendable {
        let outline: Path
        let top: CGFloat
        let bottom: CGFloat
        let fullSlices: [CGRect]
        let capsuleSlices: [CGRect]
        let leftEdge: Path
        let rightEdge: Path
        let reflectionBands: [(Path, Double)]
        /// Left and right edges, one row per half unit from `top`.
        private let rows: [(left: CGFloat, right: CGFloat)]
        /// How fast the glass widens at each row, 0…1: the shoulder faces the light.
        private let lit: [CGFloat]

        init(path: Path, capsuleHeight: CGFloat, curveSteps: Int = 24) {
            outline = path
            let polygon = Profile.flatten(path, steps: curveSteps)
            let computedTop = polygon.map(\.y).min() ?? 0
            let computedBottom = polygon.map(\.y).max() ?? 300
            top = computedTop
            bottom = computedBottom
            var rows: [(CGFloat, CGFloat)] = []
            var y = computedTop
            while y <= computedBottom {
                rows.append(Profile.span(of: polygon, at: min(y, computedBottom - 0.01)) ?? rows.last ?? (50, 50))
                y += 0.5
            }
            self.rows = rows
            // Widening per unit of height; the heel, rounding off at the bottom, is
            // not a shoulder.
            let widths = rows.map { $0.1 - $0.0 }
            var slopes = zip(widths, widths.dropFirst()).map { abs($1 - $0) / 0.5 }
            slopes.append(0)
            let heel = rows.count - 40
            for index in slopes.indices where index >= heel { slopes[index] = 0 }
            // Nor is the ring at the mouth, over the first thirty units.
            let steepest = slopes.dropFirst(60).max() ?? 1
            let computedLit = slopes.map { steepest > 0 ? min(1, $0 / steepest) : 0 }
            lit = computedLit

            fullSlices = Self.computeSlices(rows: rows, top: computedTop, bottom: computedBottom, from: 0, to: 300)
            capsuleSlices = Self.computeSlices(rows: rows, top: computedTop, bottom: computedBottom, from: 0, to: capsuleHeight)
            leftEdge = Self.computeEdge(.left, rows: rows, top: computedTop, bottom: computedBottom)
            rightEdge = Self.computeEdge(.right, rows: rows, top: computedTop, bottom: computedBottom)
            reflectionBands = [
                (Self.computeBand(rows: rows, lit: computedLit, profileTop: computedTop, from: 0.2, to: 0.3, top: computedTop + 2, bottom: computedBottom - 4, widen: 0.1), 1),
                (Self.computeBand(rows: rows, lit: computedLit, profileTop: computedTop, from: 0.37, to: 0.395, top: computedTop + 8, bottom: computedBottom - 30), 0.45),
                (Self.computeBand(rows: rows, lit: computedLit, profileTop: computedTop, from: 0.84, to: 0.88, top: computedTop + 6, bottom: computedBottom - 8), 0.28),
            ]
        }

        private static func rowIndex(_ y: CGFloat, top: CGFloat, count: Int) -> Int {
            min(max(Int(((y - top) / 0.5).rounded()), 0), count - 1)
        }

        func edges(at y: CGFloat) -> (left: CGFloat, right: CGFloat) {
            rows[Self.rowIndex(y, top: top, count: rows.count)]
        }

        /// Rects covering `top`…`bottom`, each as wide as the glass at its height;
        /// rows of nearly the same width share one rect. Each overlaps the next a
        /// little, so no seam shows between them.
        func slices(from top: CGFloat, to bottom: CGFloat, tolerance: CGFloat = 1.2) -> [CGRect] {
            Self.computeSlices(rows: rows, top: self.top, bottom: self.bottom, from: top, to: bottom, tolerance: tolerance)
        }

        private static func computeSlices(
            rows: [(left: CGFloat, right: CGFloat)],
            top profileTop: CGFloat,
            bottom profileBottom: CGFloat,
            from top: CGFloat,
            to bottom: CGFloat,
            tolerance: CGFloat = 1.2
        ) -> [CGRect] {
            var result: [CGRect] = []
            var y = max(top, profileTop)
            let end = min(bottom, profileBottom)
            while y < end - 0.01 {
                let (left, right) = rows[rowIndex(y + 0.25, top: profileTop, count: rows.count)]
                var height: CGFloat = 0.5
                while y + height < end - 0.01 {
                    let (l, r) = rows[rowIndex(y + height + 0.25, top: profileTop, count: rows.count)]
                    if abs((r - l) - (right - left)) > tolerance { break }
                    height += 0.5
                }
                height = min(height, end - y)
                let overlap: CGFloat = y + height < end - 0.01 ? 0.6 : 0
                result.append(CGRect(x: left, y: y, width: right - left, height: height + overlap))
                y += height
            }
            return result
        }

        /// The band between fractions `a` and `b` of the glass's width, following
        /// the silhouette; `widen` opens it where the shoulder is lit.
        func band(from a: CGFloat, to b: CGFloat, top: CGFloat, bottom: CGFloat, widen: CGFloat = 0) -> Path {
            Self.computeBand(rows: rows, lit: lit, profileTop: self.top, from: a, to: b, top: top, bottom: bottom, widen: widen)
        }

        private static func computeBand(
            rows: [(left: CGFloat, right: CGFloat)],
            lit: [CGFloat],
            profileTop: CGFloat,
            from a: CGFloat,
            to b: CGFloat,
            top: CGFloat,
            bottom: CGFloat,
            widen: CGFloat = 0
        ) -> Path {
            var leading: [CGPoint] = [], trailing: [CGPoint] = []
            var y = top
            while y <= bottom {
                let idx = rowIndex(y, top: profileTop, count: rows.count)
                let (left, right) = rows[idx]
                let width = right - left
                let open = lit[idx] * widen
                leading.append(CGPoint(x: left + (a - open) * width, y: y))
                trailing.append(CGPoint(x: left + (b + open * 0.6) * width, y: y))
                y += 1
            }
            var path = Path()
            path.addLines(leading + trailing.reversed())
            path.closeSubpath()
            return path
        }

        /// One side of the glass, from the top of the neck to the base.
        func edge(_ side: Side) -> Path {
            side == .left ? leftEdge : rightEdge
        }

        private static func computeEdge(
            _ side: Side,
            rows: [(left: CGFloat, right: CGFloat)],
            top: CGFloat,
            bottom: CGFloat
        ) -> Path {
            var points: [CGPoint] = []
            var y = top
            while y <= bottom {
                let (left, right) = rows[rowIndex(y, top: top, count: rows.count)]
                points.append(CGPoint(x: side == .left ? left : right, y: y))
                y += 1
            }
            var path = Path()
            path.addLines(points)
            return path
        }

        private static func flatten(_ path: Path, steps: Int) -> [CGPoint] {
            var points: [CGPoint] = []
            var current = CGPoint.zero, start = CGPoint.zero
            path.forEach { element in
                switch element {
                case let .move(to: p):
                    current = p; start = p; points.append(p)
                case let .line(to: p):
                    current = p; points.append(p)
                case let .quadCurve(to: p, control: c):
                    for k in 1...steps {
                        let t = CGFloat(k) / CGFloat(steps), u = 1 - t
                        points.append(CGPoint(
                            x: u * u * current.x + 2 * u * t * c.x + t * t * p.x,
                            y: u * u * current.y + 2 * u * t * c.y + t * t * p.y
                        ))
                    }
                    current = p
                case let .curve(to: p, control1: c1, control2: c2):
                    for k in 1...steps {
                        let t = CGFloat(k) / CGFloat(steps), u = 1 - t
                        let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                        points.append(CGPoint(
                            x: a * current.x + b * c1.x + c * c2.x + d * p.x,
                            y: a * current.y + b * c1.y + c * c2.y + d * p.y
                        ))
                    }
                    current = p
                case .closeSubpath:
                    points.append(start); current = start
                }
            }
            return points
        }

        private static func span(of polygon: [CGPoint], at y: CGFloat) -> (CGFloat, CGFloat)? {
            var xs: [CGFloat] = []
            for (p, q) in zip(polygon, polygon.dropFirst()) where (p.y <= y && y < q.y) || (q.y <= y && y < p.y) {
                xs.append(p.x + (y - p.y) * (q.x - p.x) / (q.y - p.y))
            }
            guard xs.count >= 2, let low = xs.min(), let high = xs.max() else { return nil }
            return (low, high)
        }
    }
}

extension BottleArtwork.Shape: CaseIterable {
    static let allCases: [BottleArtwork.Shape] = [.bordeaux, .burgundy, .champagne, .provence, .flute, .whisky]

    private static let profiles: [BottleArtwork.Shape: BottleGlass.Profile] = Dictionary(
        uniqueKeysWithValues: allCases.map { ($0, BottleGlass.Profile(path: $0.path, capsuleHeight: $0.capsuleHeight, curveSteps: $0.contour == nil ? 24 : 6)) }
    )

    /// The glass's edges at every height, worked out once per shape.
    var profile: BottleGlass.Profile { Self.profiles[self]! }
}
