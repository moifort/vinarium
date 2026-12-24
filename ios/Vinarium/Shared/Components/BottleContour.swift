import SwiftUI

/// The outlines of real wine bottles, traced from glassmakers' sheets and photographs:
/// half the glass's width in millimetres at each height below the mouth, joined by a
/// curve that never overshoots a measured point. A bottle drawn whole, a scanned one, the
/// turning one and the outline of a free slot all take their shape from here.
/// The Champagne one is dressed: cork, wire and ring sit under its foil.
enum BottleContour: Hashable, Sendable {
    case bordeaux, burgundy, flute, champagne, provence, clavelin, port

    /// Where the neck starts to widen and where the body reaches its width, in millimetres.
    var shoulder: (start: CGFloat, end: CGFloat) {
        switch self {
        case .bordeaux: (62, 103)
        case .burgundy: (60, 154)
        case .flute: (80, 205)
        case .champagne: (72, 187)
        case .provence: (77, 170)
        case .clavelin: (66, 118)
        case .port: (84, 122)
        }
    }

    /// The bottle's height in millimetres.
    var height: CGFloat { points[points.count - 1].y }
    /// Half the width of the body, in millimetres.
    var radius: CGFloat { points.map(\.x).max() ?? 0 }
    /// Half the width of the neck, in millimetres.
    var neck: CGFloat {
        switch self {
        case .bordeaux: 14.8
        case .burgundy: 15.35
        case .flute: 14.7
        case .champagne: 15.05
        case .provence: 12.95
        case .clavelin: 13.4
        case .port: 16.1
        }
    }

    /// The foil's length on a bottle drawn `height` units tall.
    func capsule(on height: CGFloat) -> CGFloat {
        let share: CGFloat = switch self {
        case .bordeaux, .provence: 54
        case .burgundy, .flute: 52
        case .champagne: 104
        case .clavelin: 72
        case .port: 38
        }
        return share * height / 286
    }

    /// The heights where the glass, the cork or the wire shows through the foil, as a
    /// thin line of shade and light.
    var ridges: [CGFloat] { self == .champagne ? [12, 28] : [10] }

    /// The closed outline centred on `x`, from `top` to `bottom`. A measured body, neck or
    /// shoulder bends the real contour instead of replacing it.
    func path(
        x: CGFloat, top: CGFloat, bottom: CGFloat,
        radius: CGFloat? = nil, neck: CGFloat? = nil, shoulder: (start: CGFloat, end: CGFloat)? = nil
    ) -> Path {
        let unit = (bottom - top) / height
        let body = radius ?? self.radius * unit
        let throat = neck ?? self.neck * unit
        let from = self.shoulder
        let to = shoulder ?? (top + from.start * unit, top + from.end * unit)
        let side = points.map { point in
            let half = point.x <= self.neck
                ? point.x * throat / self.neck
                : throat + (point.x - self.neck) * (body - throat) / (self.radius - self.neck)
            let y = if point.y <= from.start {
                top + point.y * (to.start - top) / from.start
            } else if point.y <= from.end {
                to.start + (point.y - from.start) * (to.end - to.start) / (from.end - from.start)
            } else {
                to.end + (point.y - from.end) * (bottom - to.end) / (height - from.end)
            }
            return CGPoint(x: half, y: y)
        }
        let slopes = Self.slopes(side)
        return Path { path in
            path.move(to: CGPoint(x: x + side[0].x, y: side[0].y))
            for sign: CGFloat in [1, -1] {
                let order = sign == 1 ? Array(side.indices) : side.indices.reversed()
                if sign == -1 { path.addLine(to: CGPoint(x: x - side[order[0]].x, y: side[order[0]].y)) }
                for (i, j) in zip(order, order.dropFirst()) {
                    let p = side[i], q = side[j], third = (q.y - p.y) / 3
                    path.addCurve(
                        to: CGPoint(x: x + sign * q.x, y: q.y),
                        control1: CGPoint(x: x + sign * (p.x + slopes[i] * third), y: p.y + third),
                        control2: CGPoint(x: x + sign * (q.x - slopes[j] * third), y: q.y - third)
                    )
                }
            }
            path.closeSubpath()
        }
    }

    /// Monotone cubic slopes (Fritsch and Carlson): a neck stays straight between two
    /// equal points where an ordinary spline would swell.
    private static func slopes(_ points: [CGPoint]) -> [CGFloat] {
        let steps = zip(points, points.dropFirst()).map { (h: $1.y - $0.y, d: ($1.x - $0.x) / ($1.y - $0.y)) }
        var result = [steps[0].d]
        for (a, b) in zip(steps, steps.dropFirst()) {
            result.append(a.d * b.d <= 0 ? 0 : 3 * (a.h + b.h) / ((2 * b.h + a.h) / a.d + (b.h + 2 * a.h) / b.d))
        }
        return result + [steps[steps.count - 1].d]
    }

    private var points: [CGPoint] { Self.measured[self]! }

    private static let measured: [BottleContour: [CGPoint]] = [
        .bordeaux: contour([
            (0, 13.75), (0.5, 14.55), (2.5, 14.55), (4, 14.95), (13.5, 14.93), (15.5, 13.69), (18.5, 13.69),
            (60, 15.35), (63.5, 15.62), (66.5, 16.09), (70, 17.26), (73.5, 19.43), (75.5, 21.11), (81, 26.65),
            (84, 29.38), (86, 30.94), (89.5, 33.05), (93, 34.72), (97, 36.09), (101.5, 37.06), (106, 37.53),
            (120, 37.8), (294, 37.66), (296.05, 37.3), (297.86, 36.26), (298.91, 35.1), (299.64, 33.71), (300, 31.66),
        ]),
        .burgundy: contour([
            (0, 14.72), (0.5, 15.52), (5.5, 15.52), (6, 14.64), (6.5, 14.6), (7, 15.38), (8, 15.92),
            (16.5, 15.92), (18, 14.73), (27, 14.92), (28, 15.1), (51.5, 15.53), (60.5, 16.15), (71, 17.52),
            (82.5, 19.75), (92.5, 22.46), (102.5, 25.79), (120, 32.47), (132.5, 36.23), (139, 37.76), (146.5, 39.15),
            (154, 40.15), (161.5, 40.8), (174, 41.2), (224, 41.02), (289.1, 41.11), (291.49, 40.69), (293.6, 39.47),
            (294.83, 38.13), (295.68, 36.51), (296.1, 34.11),
        ]),
        .flute: contour([
            (0, 13.34), (0.5, 14.14), (6.5, 14.14), (7, 13.59), (8, 14.22), (9, 14.48), (15, 14.73),
            (16, 14.54), (17.5, 13.55), (20.5, 13.45), (24.5, 13.85), (32, 14.24), (60.5, 15.06), (70.5, 15.7),
            (80.5, 16.8), (93, 18.66), (104.5, 20.78), (151.5, 31.35), (165.5, 34.14), (173, 35.39), (181, 36.46),
            (190.5, 37.42), (197.5, 37.89), (207.5, 38.29), (223.5, 38.45), (265.5, 38.45), (288.5, 38.15), (322, 38.05),
            (324.39, 37.63), (326.5, 36.41), (327.73, 35.07), (328.58, 33.45), (329, 31.05),
        ]),
        .champagne: contour([
            (0, 13.2), (0.8, 14.6), (4, 15.2), (9, 15.3), (14, 14.6), (18, 14.3), (24, 14.9),
            (29, 16.4), (32, 16.6), (35, 15.4), (37.5, 14.86), (50.5, 15.14), (64, 16.02), (72.5, 16.8),
            (82, 18), (89.5, 19.17), (106, 22.44), (118.5, 25.68), (128.5, 28.79), (150, 36.47), (161.5, 39.73),
            (168, 41.27), (173, 42.24), (180, 43.25), (187, 43.93), (198, 44.4), (218, 44.25), (294, 44.48),
            (299, 44.33), (302.5, 43.83), (309, 43.83), (311.39, 43.41), (313.5, 42.19), (314.73, 40.85), (315.58, 39.23),
            (316, 36.83),
        ]),
        .provence: contour([
            (0, 12.06), (0.5, 12.86), (3, 12.86), (4.5, 13.26), (15.5, 13.23), (17.5, 12.23), (23.5, 12.23),
            (25, 12.48), (34.5, 12.48), (37, 12.74), (70.5, 13.42), (77, 13.82), (83, 14.5), (90.5, 15.79),
            (98, 17.59), (143.5, 30.56), (152.5, 32.95), (162, 34.87), (166.5, 35.44), (171, 35.77), (177, 35.84),
            (188.5, 35.54), (212.5, 34.63), (249.5, 32.9), (256, 32.76), (265, 33.27), (283, 35.54), (289.5, 36.2),
            (296.5, 36.5), (303.5, 36.33), (323, 34.53), (325.39, 34.11), (327.5, 32.9), (328.73, 31.55), (329.58, 29.93),
            (330, 27.53),
        ]),
        .clavelin: contour([
            (0, 9.8), (0.5, 10.6), (2.5, 10.6), (3.5, 11.93), (5, 12.86), (6, 12.35), (6.5, 12.36),
            (7, 10.8), (7.5, 11.05), (8, 11.39), (10, 14.17), (11.5, 15.85), (13, 16.5), (13.5, 16.98),
            (14.5, 16.82), (15.5, 16.38), (16.5, 15.68), (18, 14.13), (20, 13.72), (20.5, 12.94), (24.5, 12.66),
            (26, 13.01), (26.5, 12.78), (27, 13.03), (28.5, 12.9), (29, 13.12), (48.5, 13.83), (56.5, 14.4),
            (66, 15.83), (72, 17.03), (76.5, 18.18), (80.5, 19.52), (84, 20.97), (89, 23.56), (92, 25.46),
            (94.5, 27.48), (97.5, 30.31), (105, 38.48), (109, 41.68), (111, 42.76), (113, 43.51), (115, 44.05),
            (118, 44.54), (125, 45), (240, 45), (242.39, 44.58), (244.5, 43.36), (245.73, 42.02), (246.58, 40.39),
            (247, 38),
        ]),
        .port: contour([
            (0, 13.66), (0.5, 14.46), (6, 14.49), (15.5, 15.5), (17.5, 15.46), (19, 13.98), (20, 13.76),
            (24.5, 15.55), (25, 15.35), (26.5, 13.76), (27, 13.67), (53, 17.02), (63, 18.09), (71, 18.48),
            (84.5, 18.32), (87.5, 18.61), (90, 19.48), (92.5, 21.17), (95, 23.54), (101.5, 30.64), (104.5, 33.16),
            (107.5, 35.16), (111.5, 37.2), (116.5, 39.02), (121, 40.03), (125.5, 40.49), (131.5, 40.51), (250.5, 37.44),
            (286.5, 36.66), (299.5, 36.56), (301.89, 36.14), (304, 34.92), (305.23, 33.58), (306.08, 31.95), (306.5, 29.56),
        ]),
    ]

    /// Height below the mouth and half width, the order a sheet gives them in.
    private static func contour(_ values: [(CGFloat, CGFloat)]) -> [CGPoint] {
        values.map { CGPoint(x: $0.1, y: $0.0) }
    }
}

#Preview("Real contours") {
    HStack(alignment: .bottom, spacing: 8) {
        ForEach([BottleContour.bordeaux, .burgundy, .flute, .champagne, .provence, .clavelin, .port], id: \.self) { contour in
            contour.path(x: 26, top: 0, bottom: 143).frame(width: 52, height: 143)
        }
    }
    .padding()
}
