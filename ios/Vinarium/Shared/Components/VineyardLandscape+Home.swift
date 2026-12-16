import SwiftUI
import UIKit

/// The home's painting: the whole top of the home, from the top of the screen to the
/// foot of the wines ready to open, in the approved mockup's drawing space (402 × 489),
/// stretched to the frame it is given. Each region paints in its own tones, a dusk in
/// dark appearance and a clear day in light: the sky over the figures, a round sun left
/// of the bottle's neck, the region's landmark, the vines, the hedge, then the ground
/// the section ends on, darkened behind the slot line. A port of the mockup's `paint()`
/// stroke for stroke, from the same seed.
struct HomePainter {
    let scene: VineyardLandscape.Scene
    let dark: Bool

    static let width: CGFloat = 402
    static let height: CGFloat = 489

    /// Per region, the mockup's `tones`: the dusk sky (0 to 3), the far hills (4 to 6),
    /// the ink of the buildings (7), the near rows (8), the darker brush (9), the ground
    /// the section ends on (10), the far rows and their light (11, 12), the banks (13),
    /// the water (14), then the day sky (15 to 17).
    private static let palettes: [[UInt32]] = [
        [0x28213F, 0x5B537F, 0xB37797, 0xFFBA9D, 0xC7818C, 0x9E5E79, 0x774766, 0x502F52, 0x482748, 0x351C38, 0x312038, 0x924359, 0xCB6272, 0x713451, 0x7C87A6, 0xA9CEFB, 0xC7DDFA, 0xFFE0C4],
        [0x152F44, 0x41617A, 0x77989B, 0xFBC995, 0xAFA8A5, 0x80818C, 0x5A6277, 0x394C59, 0x254346, 0x17363A, 0x143137, 0x58856A, 0xB5BC76, 0x396250, 0x679494, 0x9CCEEE, 0xCDE9EF, 0xFFE4BD],
        [0x102D48, 0x456981, 0x91A9B5, 0xFFDCB2, 0xA5B6B5, 0x678C9D, 0x426B82, 0x284B65, 0x2B5261, 0x1C3948, 0x183442, 0x72A788, 0xC2D395, 0x477F73, 0x75A9B6, 0xA2D4F4, 0xC7E9F9, 0xFFEFD2],
        [0x222544, 0x53658F, 0xB188A6, 0xFFB391, 0x9890B5, 0x6A6F9C, 0x4F5C88, 0x30395B, 0x273F60, 0x202C4C, 0x202C4C, 0xB5656E, 0xE7A38F, 0x7C495E, 0x4A99AD, 0x89C7F1, 0xBCE2EF, 0xFFD6B8],
        [0x27213F, 0x614B72, 0xB37883, 0xFFBC85, 0xC9797A, 0xA45667, 0x79445D, 0x542D4B, 0x45203D, 0x39203B, 0x311C34, 0x9B4E56, 0xED9372, 0x753C51, 0x988B9A, 0xA3C8ED, 0xC8DFF8, 0xFFCEB2],
        [0x152F46, 0x43647F, 0x85A9B2, 0xFFCD9C, 0x83A8B5, 0x588899, 0x366172, 0x244356, 0x224653, 0x193A46, 0x173444, 0x76A98A, 0xBDC784, 0x478279, 0x61A3AF, 0xA2D4F2, 0xC9E6F4, 0xFFE6C4],
        [0x1B2C4A, 0x505A81, 0x938A9C, 0xFFC187, 0xAC8D9F, 0x806F91, 0x575878, 0x373D5A, 0x294557, 0x1C3845, 0x193240, 0x73A37B, 0xDBB976, 0x4C7B65, 0x7395A8, 0xAECFF3, 0xD5E6F7, 0xFFDBB0],
        [0x112C48, 0x3B6386, 0x7199B4, 0xFFD4AF, 0x9EB4CF, 0x7393B6, 0x466E9A, 0x284866, 0x1F4356, 0x163144, 0x152F42, 0x6E9990, 0xAED3B0, 0x477669, 0x5296AE, 0x8CC3F1, 0xC4E6F7, 0xFFE8D0],
    ]

    /// A region's tones; the plain vineyard borrows the Loire's.
    static func tones(of region: VineyardLandscape.Scene.Region) -> [UInt32] {
        palettes[region == .plain ? VineyardLandscape.Scene.Region.loire.rawValue : region.rawValue]
    }

    /// The colour the home's section ends on.
    static func ground(of region: VineyardLandscape.Scene.Region) -> Color { Color(hex: tones(of: region)[10]) }

    // The scene's geometry: the horizon, the landmark's place, the sun.
    private let h: CGFloat = 329
    private let tx: CGFloat = 191
    private let sun = CGPoint(x: 268, y: 171)
    private let sunRadius: CGFloat = 21

    /// Paints, and returns where the random sequence stopped, for the grain.
    func paint(in context: inout GraphicsContext, size: CGSize) -> UInt32 {
        let W = Self.width, H = Self.height, h = self.h, tx = self.tx, sun = self.sun, dark = self.dark
        let scaleX = size.width / W, scaleY = size.height / H
        context.scaleBy(x: scaleX, y: scaleY)
        let r = scene.region.rawValue, rf = CGFloat(r)
        var random = SeededRandom(seed: UInt32(1046 + 300 * r))
        var c = Canvas2D(context: context, width: W, height: H)
        let t = Self.tones(of: scene.region)
        let tone: (Int) -> Color = { Color(hex: t[$0]) }
        // The mockup's `p`.
        let p: [Color] = [
            tone(15), tone(16), tone(17), Color(hex: dark ? 0xFFF1C5 : 0xFFF3BE), tone(4), tone(5), tone(6),
            tone(11), tone(13), tone(8), tone(10), tone(12), Color(hex: 0xFFE5BF),
        ]
        let ink = tone(7), inkHex = t[7], light = Color(hex: 0xFFEFD6), water = tone(14)

        // The sky, from the top of the screen to the horizon.
        let sky: [(CGFloat, Color)] = dark
            ? [(0, tone(0)), (0.44, tone(1)), (0.68, tone(2)), (0.96, tone(3)), (1, tone(3))]
            : [(0, tone(15)), (0.55, tone(16)), (0.96, tone(17)), (1, tone(17))]
        c.rect(0, 0, W, H, gradient: c.vertical(0, 365, sky))
        c.context.fill(
            Path(CGRect(x: 0, y: 0, width: W, height: H)),
            with: .radialGradient(
                Gradient(stops: dark
                    ? [.init(color: Color(hex: 0xFFD3A7, alpha: 0x95), location: 0),
                       .init(color: Color(hex: 0xFFC49A, alpha: 0x36), location: 0.42),
                       .init(color: Color(hex: 0xFFEABD, alpha: 0), location: 1)]
                    : [.init(color: Color(hex: 0xFFF9CF, alpha: 0xB8), location: 0),
                       .init(color: Color(hex: 0xFFF0C0, alpha: 0x4D), location: 0.42),
                       .init(color: Color(hex: 0xFFEABD, alpha: 0), location: 1)]),
                center: sun, startRadius: 0, endRadius: 140
            )
        )
        if dark {
            // The dusk deepening on the left, where the words stand.
            c.context.fill(
                Path(CGRect(x: 0, y: 0, width: W, height: H)),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color(hex: 0x09162F, alpha: 0x73), location: 0),
                        .init(color: Color(hex: 0x141A34, alpha: 0x40), location: 0.53),
                        .init(color: Color(hex: 0x0E2032, alpha: 0), location: 1),
                    ]),
                    startPoint: .zero, endPoint: CGPoint(x: 295, y: 0)
                )
            )
        }
        // The haze over the horizon.
        for _ in 0..<48 {
            let x = random.next() * W, y = h - 56 + random.next() * 54
            let a = random.next() * 35, b = random.next() * 0.95
            c.oval(x, y, a, b, dark ? Color(hex: 0xFFE9CC, alpha: 0x3A) : Color(hex: 0xFFFEF3, alpha: 0x85), rotation: -0.027)
        }
        var clouds = c
        clouds.context.opacity = dark ? 0.5 : 0.84
        clouds.cloud(66, h - 36, 0.75)
        clouds.cloud(362, h - 49, 0.66)
        clouds.cloud(133, h - 30, 0.36)
        // Round on screen whatever the frame's proportions.
        c.oval(sun.x, sun.y, sunRadius, sunRadius * scaleX / scaleY, p[3])
        for i in 0..<4 {
            let fi = CGFloat(i)
            let x = 232 + fi * 6, y = h - 49 + sin(fi * 1.6) * 6
            let s = random.next() * 2 + 1
            c.line([(x - s, y - 1), (x - 0.4, y - 0.5), (x, y + 0.6), (x + s * 0.4, y - 0.6), (x + s * 1.3, y - 1.6)],
                   Color(hex: inkHex, alpha: 0x88), 0.8)
        }

        // The far hills.
        for i in 0..<3 {
            let fi = CGFloat(i)
            let amplitude = 9 + CGFloat(r % 3) * 3
            let f: (CGFloat) -> CGFloat = { x in
                let wave = amplitude * sin(x / 48 + fi * 1.35 + rf) + cos(x / 24 + fi * 40) * 4
                return h + 12 + fi * 13 - 6 + wave + sin(x / 10 + 5 * fi) * 2 + cos(x / 5)
            }
            c.hill(&random, f, p[4 + i], jitter: 1.6)
            if i == 2 { c.shrubs(&random, f, p[6], depth: 4) }
        }

        var field: (CGFloat) -> CGFloat = { x in h + 76 + 8 * sin(x / 57 + rf) }
        let near: (CGFloat) -> CGFloat = { x in H - 85 + 19 * sin((x - 114) / 77 + rf * 0.8) + cos(x / 37) * 4 }
        let deep = ink

        switch scene.region {
        case .bordeaux:
            c.waterline(&random, y: h + 30, depth: 64, top: Color(hex: 0xFFD1AA), water: water, sunX: sun.x, deep: deep)
            let bank: (CGFloat) -> CGFloat = { x in h + 51 + 21 * sin((x - tx) / 99 - 1.6) + cos(x / 34) * 2 }
            c.band(&random, bank, tone(13), depth: 4)
            c.estate(&random, tx, bank(tx) - 1, 0.9, ink: ink, lit: p[12], ground: p[6])
            for i in 0..<5 {
                let x = tx + 61 + CGFloat(i) * 7
                c.tree(&random, x, bank(x), 16 + random.next() * 19, ink)
            }
            c.sail(88, h + 41, 0.75, ink: ink)
            field = { x in h + 67 + 12 * sin(x / 75 + 3) }
        case .burgundy:
            let bump: (CGFloat) -> CGFloat = { x in h + 32 - sin(x / 67) * 17 + cos(x / 44) * 8 }
            c.band(&random, bump, tone(5))
            c.vineyard(&random, { bump($0) + 3 }, focus: 310, tone(11), light: tone(12), slope: -40)
            let bank: (CGFloat) -> CGFloat = { x in h + 54 + 14 * sin((x - tx) / 62 - 1.6) }
            c.band(&random, bank, tone(13), depth: 6)
            c.village(&random, tx, bank(tx) - 7, 0.87, roof: Color(hex: 0xA34430), ground: p[6], ink: ink, light: light)
            field = { x in h + 77 + 13 * sin((x - 64) / 68) }
        case .champagne:
            let crest: (CGFloat) -> CGFloat = { x in h + 30 + 12 * sin((x - tx) / 84 - 2) }
            c.band(&random, crest, tone(6))
            c.vineyard(&random, crest, focus: tx + 90, tone(11), light: tone(12), slope: 10)
            let f: (CGFloat) -> CGFloat = { x in h + 63 - 19 * cos((x - tx) / 71) }
            c.band(&random, f, tone(13), depth: 7)
            for i in 0..<8 {
                let x = tx + CGFloat(i) * 9 - 47
                c.tree(&random, x, f(x) + 4, 14 + random.next() * 19, ink)
            }
            var church = c
            church.context.translateBy(x: tx, y: f(tx))
            church.context.scaleBy(x: 0.86, y: 0.86)
            church.house(0, 0, 45, 19, roof: ink, ink: ink, light: light)
            church.rect(-9, -32, 18, 30, light)
            church.rect(-10, -36, 20, 5, ink)
            for i: CGFloat in [-8, 7] {
                church.rect(i - 3, -43, 7, 27, light)
                church.rect(i - 3, -44, 7, 4, ink)
                church.rect(i - 0.5, -38, 1.8, 8, ink)
                church.rect(i, -47, 1, 5, ink)
            }
            church.oval(1, -23, 3, 3, ink)
            church.rect(-1, -16, 4, 10, ink)
            field = { x in h + 70 + 12 * cos(x / 46) }
        case .provence:
            let y = h + 23
            c.waterline(&random, y: y, depth: H - y, top: Color(hex: 0x96CFD4), water: water, sunX: sun.x, deep: deep)
            for i in 0..<2 {
                let dx = CGFloat(i) * 36
                c.polygon([
                    (0, y - 25 + dx), (39, y - 31 + dx * 0.6), (88, y - 24 + dx * 0.5),
                    (105, y - 10 + dx * 0.5), (175 - dx, y + 3 + dx * 0.5), (0, y + 3 + dx * 0.5),
                ], p[5 + i])
            }
            c.polygon([(W, y - 30), (W - 42, y - 22), (W - 52, y - 8), (W - 89, y - 4), (W - 110, y + 6), (W, y + 6)], tone(6))
            c.sail(279, y + 36, 1.22, ink: ink)
            c.sail(245, y + 25, 0.65, ink: ink)
            c.sail(130, y + 23, 0.62, ink: ink)
            let f: (CGFloat) -> CGFloat = { x in h + 62 - 24 * cos((x - tx) / 55) + 7 * cos(x / 19) }
            c.band(&random, f, tone(7), depth: 6)
            c.village(&random, tx, f(tx) - 2, 0.73, roof: Color(hex: 0xC84C2A), ground: p[6], ink: ink, light: light, spire: false)
            c.pine(&random, 60, f(60) + 14, 0.82, umbrella: true, ink: ink)
            c.pine(&random, 379, f(379) + 28, 1.43, umbrella: true, ink: ink)
            field = { x in h + 89 + 12 * sin(x / 51) }
        case .rhone:
            let riverX: CGFloat = 246
            for i in 0..<2 {
                let fi = CGFloat(i)
                let f: (CGFloat) -> CGFloat = { x in h + 27 + 28 * fi - 38 * cos((x - 12) / 81 + fi * 0.34) + cos(x / 24) * 6 }
                c.band(&random, f, i == 1 ? tone(6) : tone(4))
                for j in 0..<6 {
                    let terrace = stride(from: CGFloat(0), to: W, by: 3).map { ($0, f($0) + 6 + CGFloat(j) * 5) }
                    c.line(terrace, Color(hex: 0xFFB476, alpha: 0xB3), 1.8)
                }
            }
            let yy = h + 29
            var river = Path()
            river.move(to: CGPoint(x: riverX - 32, y: yy))
            river.addCurve(to: CGPoint(x: riverX - 89, y: yy + 87), control1: CGPoint(x: riverX + 130, y: yy + 7), control2: CGPoint(x: riverX - 112, y: yy + 32))
            river.addLine(to: CGPoint(x: riverX + 53, y: yy + 87))
            river.addCurve(to: CGPoint(x: riverX - 32, y: yy), control1: CGPoint(x: riverX - 72, y: yy + 53), control2: CGPoint(x: riverX + 151, y: yy + 3))
            c.context.fill(river, with: .color(Color(hex: 0x73D7EB)))
            let crest: (CGFloat) -> CGFloat = { x in h + 60 - 37 * cos((x - tx) / 62) + 21 * sin((x - 173) / 52) }
            c.band(&random, crest, tone(7))
            let top = crest(tx)
            c.rect(tx - 7, top - 27, 16, 30, Color(hex: 0xF3A268))
            c.rect(tx + 3, top - 27, 7, 30, Color(hex: 0xBA5342))
            for i in stride(from: CGFloat(-7), to: 8, by: 5) { c.rect(tx + i, top - 30, 3, 4, Color(hex: 0xFFCC7C)) }
            c.rect(tx - 3, top - 21, 3, 5, ink)
            c.tree(&random, tx + 18, top + 3, 37, ink)
            field = { x in crest(x) + 15 }
        case .loire:
            let y = h + 38
            c.waterline(&random, y: y, depth: H - y, top: Color(hex: 0xD0E7DC), water: water, sunX: sun.x, deep: deep)
            c.estate(&random, tx, y - 6, 1.15, ink: ink, lit: p[12], ground: p[6])
            for _ in 0..<60 {
                let x = tx - 36 + random.next() * 74
                let yy = y + 7 + random.next() * 6
                c.rect(x, yy, 1 + random.next() * 6, 0.45, Color(hex: 0xE8FFFF, alpha: 0xBA))
            }
            for i in 0..<7 {
                let x = tx - 36 + CGFloat(i) * 12
                c.rect(x, y - 9, 12, 16, light)
                c.oval(x + 6, y + 7, 4.7, 8, water)
                c.rect(x + 1, y + 7, 10, 5, water)
                c.rect(x, y - 10, 12, 2, ink)
            }
            for _ in 0..<14 {
                let x = W - 35 - random.next() * 45
                c.tree(&random, x, y, 10 + random.next() * 35, ink)
            }
            c.sail(74, y + 25, 0.91, ink: ink)
            field = { x in h + 91 + 12 * sin(x / 62 + 1) }
        case .alsace:
            for i in 0..<2 {
                let fi = CGFloat(i)
                let f: (CGFloat) -> CGFloat = { x in h + 13 + fi * 29 - 27 * sin(x / 64 + fi * 3) - 11 * cos(x / 43) }
                c.band(&random, f, i == 1 ? tone(6) : tone(5), depth: 6)
                for _ in 0..<88 {
                    let x = random.next() * W
                    c.pine(&random, x, f(x) + 4, 0.09 + random.next() * 0.21, ink: ink)
                }
            }
            let f: (CGFloat) -> CGFloat = { x in h + 62 - 14 * cos((x - tx) / 69) }
            c.band(&random, f, tone(7), depth: 4)
            c.village(&random, tx, f(tx) - 5, 1.31, roof: Color(hex: 0xAF3531), ground: p[6], ink: ink, light: light)
            field = { x in h + 80 + 16 * sin(x / 57 + 1) }
        case .savoie:
            c.mountain(350, h - 67, 116, p[4], ink: inkHex)
            c.mountain(137, h - 10, 93, tone(4), ink: inkHex)
            c.mountain(61, h - 12, 100, tone(5), ink: inkHex)
            c.mountain(233, h - 9, 75, tone(6), ink: inkHex)
            let shore: (CGFloat) -> CGFloat = { x in h + 46 - 20 * cos(x / 74) }
            c.band(&random, shore, tone(7))
            c.waterline(&random, y: h + 51, depth: H - h - 51, top: Color(hex: 0xE2E9DB), water: water, sunX: sun.x, deep: deep)
            c.sail(270, h + 67, 0.67, ink: ink)
            let f: (CGFloat) -> CGFloat = { x in h + 87 - 22 * cos((x - tx) / 63) }
            c.band(&random, f, tone(7))
            c.house(tx, f(tx) + 3, 31, 13, roof: Color(hex: 0x6B3235), ink: ink, light: light)
            for x: CGFloat in [12, 22, 32, 55, 322, 350, 377, 385, 401] {
                c.pine(&random, x, f(x) + 10, 0.46 + random.next() * 0.82, ink: ink)
            }
            field = { x in f(x) + 22 }
        case .plain:
            break
        }

        // The vines: far rows in the light, near rows in front.
        let fieldNow = field
        let clamp: (CGFloat) -> CGFloat = { x in min(fieldNow(x), H - 65) }
        c.vineyard(&random, clamp, focus: 161, p[7], light: Color(hex: t[12], alpha: 0xBC), slope: -52 + rf * 8)
        let base: (CGFloat) -> CGFloat = { x in max(near(x), clamp(x) + 12) }
        c.vineyard(&random, base, focus: 55, p[9], light: p[8], slope: r % 2 == 1 ? 109 : 154)
        if scene.region == .burgundy || scene.region == .champagne {
            let wall = stride(from: CGFloat(0), to: W, by: 2).map { ($0, base($0) + 1) }
            c.line(wall, Color(hex: scene.region == .burgundy ? 0xE49556 : 0xFBEEC6), 3)
            c.line(wall, p[9], 0.6)
        }
        for _ in 0..<24 {
            let x = random.next() * W, y = base(x) + 4
            if x < 28 || x > W - 45 { c.tree(&random, x, y, random.next() * 42 + 10, p[9]) }
        }

        // The hedge in front.
        var x: CGFloat = 0
        while x < W {
            let y = H - 42 - pow((x - W * 0.46) / (W * 0.54), 2) * 23
            c.oval(x, y + random.next() * 9, 4, random.next() * 8, p[10])
            c.rect(x, y + 6, 2, H - y, p[10])
            x += 1.1
        }

        // The section's ground rising behind the slot line and the dots, darker under
        // the slot line so it reads in white.
        let panel = t[10]
        c.rect(0, 365, W, H - 365, gradient: c.vertical(365, 451, [
            (0, Color(hex: panel, alpha: 0)), (0.46, Color(hex: panel, alpha: 0x37)),
            (0.83, Color(hex: panel, alpha: 0xBE)), (1, Color(hex: panel)),
        ]))
        var shade = c.context
        shade.translateBy(x: 70, y: 407)
        shade.scaleBy(x: 1, y: 0.38)
        shade.fill(
            Path(CGRect(x: -70, y: -175, width: W, height: 385)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: Color(hex: panel, alpha: 0xDB), location: 0),
                    .init(color: Color(hex: panel, alpha: 0x97), location: 0.43),
                    .init(color: Color(hex: panel, alpha: 0), location: 1),
                ]),
                center: .zero, startRadius: 0, endRadius: 154
            )
        )
        return random.seed
    }

    /// The painting with the mockup's grain over it: each pixel lifted or lowered a
    /// little, a touch more in its lower third.
    static func grained(_ image: UIImage, seed: UInt32) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        let width = cgImage.width, height = cgImage.height, bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        guard let context = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var random = SeededRandom(seed: seed)
        let count = pixels.count, lower = Int(Double(count) * 0.68)
        var i = 0
        while i < count {
            let g = Int(((random.next() + random.next() - 1) * (i > lower ? 7 : 4)).rounded())
            for k in 0..<3 {
                pixels[i + k] = UInt8(clamping: Int(pixels[i + k]) + g)
            }
            i += 4
        }
        guard let grained = context.makeImage() else { return nil }
        return UIImage(cgImage: grained, scale: image.scale, orientation: .up)
    }
}
