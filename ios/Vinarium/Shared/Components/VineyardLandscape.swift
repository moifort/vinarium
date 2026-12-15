import SwiftUI

/// A painted vineyard at dusk or in the morning: a low sun, rolling hills, a château on the
/// crest, rows of vines running down to the viewer and a dark hedge in front. Drawn
/// once per palette, layout, appearance and size from a fixed seed, so a wine always
/// stands in the same landscape, then kept as an image: scrolling repaints nothing.
/// The card layout leaves its left half calm for the words set over it; the page
/// layout frames a bottle standing in the middle.
struct VineyardLandscape: View {
    var palette: Palette = .dusk
    var layout: Layout = .card

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    /// The red wines' pink evening, or the white wines' green and cream morning.
    enum Palette: Hashable { case dusk, morning }

    /// A card on the home screen, or the top of a wine's page.
    enum Layout: Hashable { case card, page }

    var body: some View {
        GeometryReader { proxy in
            if let image = Self.image(
                palette: palette, layout: layout, dark: colorScheme == .dark,
                size: proxy.size, scale: displayScale
            ) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Cache

    private struct Key: Hashable {
        let palette: Palette
        let layout: Layout
        let dark: Bool
        let width: Int
        let height: Int
    }

    /// The paintings already made: a few hundred kilobytes each, and only a handful
    /// of keys in a session (two palettes, two layouts, two appearances).
    @MainActor private static var painted: [Key: UIImage] = [:]

    @MainActor
    private static func image(palette: Palette, layout: Layout, dark: Bool, size: CGSize, scale: CGFloat) -> UIImage? {
        guard size.width > 0, size.height > 0 else { return nil }
        let key = Key(palette: palette, layout: layout, dark: dark, width: Int(size.width), height: Int(size.height))
        if let image = painted[key] { return image }
        let renderer = ImageRenderer(
            content: Canvas { context, size in
                Painter(palette: palette, layout: layout, dark: dark).paint(in: &context, size: size)
            }
            .frame(width: CGFloat(key.width), height: CGFloat(key.height))
        )
        renderer.scale = scale
        renderer.isOpaque = true
        let image = renderer.uiImage
        painted[key] = image
        return image
    }
}

// MARK: - Painting

/// The painting itself, in the board's drawing space (366 × 280 for a card,
/// 402 × 385 for a page), stretched to the frame it is given.
private struct Painter {
    let palette: VineyardLandscape.Palette
    let layout: VineyardLandscape.Layout
    let dark: Bool

    private var page: Bool { layout == .page }
    private var width: CGFloat { page ? 402 : 366 }
    private var height: CGFloat { page ? 385 : 280 }

    /// Sky top, sky middle, horizon, sun, three far hills, crest, middle hill, near
    /// rows, hedge, light between the far rows, the château's lit walls.
    private var colors: [Color] {
        let hex: [UInt32] = if dark && palette == .morning {
            // A clear blue night over green hills: cool and bright, never yellowed.
            [0x101A44, 0x2E4C9A, 0x6FA6E8, 0xF4F7FF, 0x5B8FC9, 0x3F72A8, 0x2C6A6E, 0x1F5A4E, 0x154438, 0x0D2E26, 0x081C18, 0x6CC7A0, 0xE6F0FF]
        } else if dark {
            // A magenta dusk: vivid pinks and corals, a pale rosy moon.
            [0x24124A, 0x7A2A78, 0xFF6F7D, 0xFFE4EC, 0xE0628A, 0xB8467A, 0x8C2F68, 0x661F55, 0x461642, 0x2A0E2C, 0x1A0A1C, 0xFF8A93, 0xFFD6E0]
        } else if palette == .morning {
            // A clear morning: sky blue, mint horizon, fresh greens.
            [0xBFDDF5, 0xE6F3FA, 0xA8E0D0, 0xFFFFFF, 0x9CD0C2, 0x78BBA6, 0x56A287, 0x3F8A6C, 0x2B6F53, 0x1A523B, 0x0F3A29, 0x9AD49A, 0xF4FAF7]
        } else {
            // A rosy evening: pink sky, coral horizon, raspberry hills.
            [0xF6CFDD, 0xFFDCE2, 0xFF8F8A, 0xFFF5F6, 0xF5A0B0, 0xE47D93, 0xCA5C7A, 0xA33E62, 0x74264B, 0x4A1636, 0x2E0E26, 0xF4848F, 0xFFE8EE]
        }
        return hex.map { Color(hex: $0) }
    }

    /// The glow round the sun and the haze across it: warm by day, cool at night.
    private var glow: Color {
        switch (dark, palette) {
        case (true, .morning): Color(hex: 0xA8C8FF)
        case (true, .dusk): Color(hex: 0xFF9BC0)
        case (false, .morning): Color(hex: 0xFFFFFF)
        case (false, .dusk): Color(hex: 0xFFB3C4)
        }
    }
    private var haze: Color { dark ? Color(hex: palette == .morning ? 0xDDE8FF : 0xFFE0EC) : Color(hex: 0xFFFFFF) }

    func paint(in context: inout GraphicsContext, size: CGSize) {
        let W = width, H = height
        let scaleX = size.width / W, scaleY = size.height / H
        context.scaleBy(x: scaleX, y: scaleY)
        var random = SeededRandom(seed: 1046)
        let p = colors

        // The sky, then the sun and its glow.
        context.fill(
            Path(CGRect(x: 0, y: 0, width: W, height: H)),
            with: .linearGradient(
                Gradient(stops: [.init(color: p[0], location: 0), .init(color: p[1], location: 0.63), .init(color: p[2], location: 1)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: H)
            )
        )
        // On a card the sun rises high on the right, just left of the bottle's
        // neck with a little air between: the words take the left side, capped short
        // of it, so a title never runs over the sun. On the page it stands clear of the toolbar.
        let sun = page ? CGPoint(x: 296, y: 150) : CGPoint(x: 250, y: 54)
        let sunRadius: CGFloat = page ? 36 : 24
        context.fill(
            Path(CGRect(x: 0, y: 0, width: W, height: H)),
            with: .radialGradient(
                Gradient(colors: [glow.opacity(0.47), glow.opacity(0)]),
                center: sun, startRadius: 0, endRadius: 120
            )
        )
        // Round on screen whatever the frame's proportions: the painting is stretched
        // to its frame, so the sun's height is corrected for it.
        oval(&context, sun.x, sun.y, sunRadius, sunRadius * scaleX / scaleY, p[3])
        // Haze drawn across the sun.
        for _ in 0..<48 {
            let x = random.next() * W, y = sun.y - 47 + random.next() * 74
            if x < (page ? 0 : 216) { continue }
            oval(&context, x, y, random.next() * 42, random.next() * 0.65, haze.opacity(0.31), rotation: -0.035)
        }

        let top = H - (page ? 170 : 94)
        for i in 0..<3 {
            let a = CGFloat(i) * 81
            hill(&context, &random, color: p[4 + i], jitter: 1.45) { x in
                top + 13 * CGFloat(i) - 3 + sin((x + a) / 44) * 10 + cos((x + a) / 21) * 3
                    + sin((x + a) / 9) * 1.6 + sin((x + a) / 2) * 0.7
            }
        }

        // The crest, its woods and the château.
        let crest: (CGFloat) -> CGFloat = { x in
            top + 28 + 12 * sin((x - 135) / 68) + 4 * cos(x / 31) + (page ? 0 : 9 * cos(x / 56))
        }
        hill(&context, &random, color: p[7], jitter: 1, crest)
        for _ in 0..<390 {
            let x = random.next() * W
            oval(&context, x, crest(x), random.next() * 4, random.next() * 3, p[7])
        }
        let estateX: CGFloat = page ? 83 : 188
        estate(&context, &random, at: CGPoint(x: estateX, y: crest(estateX) - 1), scale: page ? 0.91 : 0.71, p)
        for _ in 0..<12 {
            let x = random.next() * W
            if abs(x - estateX) > 48 && (page || x > 155) {
                tree(&context, &random, x: x, y: crest(x) + 2, height: 6 + random.next() * 17, color: p[7])
            }
        }

        let middle: (CGFloat) -> CGFloat = { x in top + (page ? 54 : 37) + sin(x / 73) * 13 + cos(x / 121) * 12 }
        hill(&context, &random, color: p[8], jitter: 1, middle)
        for _ in 0..<320 {
            let x = random.next() * W
            oval(&context, x, middle(x), random.next() * 5, random.next() * 4.6, p[8])
        }

        // The vines: far rows in the light, near rows dark.
        let field: (CGFloat) -> CGFloat = { x in top + (page ? 72 : 46) + cos((x - 85) / 75) * 14 + sin(x / 95) * 9 }
        vineyard(&context, &random, ground: field, focus: page ? 240 : 162, color: p[7], light: p[11], slope: -50)
        let near: (CGFloat) -> CGFloat = { x in H - (page ? 87 : 50) + sin((x - 148) / 81) * 23 + cos(x / 45) * 3 }
        vineyard(&context, &random, ground: near, focus: page ? 85 : 44, color: p[9], light: p[8], slope: 155)
        for _ in 0..<32 {
            let x = page ? W - 55 + random.next() * 55 : W - 40 + random.next() * 40
            tree(&context, &random, x: x, y: near(x) + random.next() * 6, height: random.next() * 52 + 18, color: p[9])
        }

        // The hedge in front.
        var x: CGFloat = 0
        while x < W {
            let y = H - (page ? 24 : 11) - pow((x - W * 0.46) / (W * 0.54), 2) * 35
            oval(&context, x, y + random.next() * 9, 4, random.next() * 8, p[10])
            context.fill(Path(CGRect(x: x, y: y + 6, width: 2, height: H - y)), with: .color(p[10]))
            x += 1.1
        }
        context.fill(
            Path(CGRect(x: 0, y: H - 80, width: W, height: 80)),
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0x290D21).opacity(0), page ? Color(hex: 0x250F23).opacity(0.27) : Color(hex: 0x260D24).opacity(0.77)]),
                startPoint: CGPoint(x: 0, y: H - 80), endPoint: CGPoint(x: 0, y: H)
            )
        )
    }

    // MARK: Shapes

    private func oval(
        _ context: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat,
        _ color: Color, rotation: CGFloat = 0
    ) {
        let rect = CGRect(x: -a, y: -b, width: 2 * a, height: 2 * b)
        let path = Path(ellipseIn: rect)
            .applying(CGAffineTransform(rotationAngle: rotation).concatenating(CGAffineTransform(translationX: x, y: y)))
        context.fill(path, with: .color(color))
    }

    private func polygon(_ context: inout GraphicsContext, _ points: [CGPoint], _ color: Color) {
        guard let first = points.first else { return }
        var path = Path()
        path.move(to: first)
        for point in points.dropFirst() { path.addLine(to: point) }
        path.closeSubpath()
        context.fill(path, with: .color(color))
    }

    private func hill(
        _ context: inout GraphicsContext, _ random: inout SeededRandom, color: Color, jitter: CGFloat,
        _ ground: (CGFloat) -> CGFloat
    ) {
        var points = [CGPoint(x: 0, y: height)]
        var x: CGFloat = 0
        while x <= width {
            points.append(CGPoint(x: x, y: ground(x) + random.next() * jitter))
            x += 1
        }
        points.append(CGPoint(x: width, y: height))
        polygon(&context, points, color)
    }

    private func tree(
        _ context: inout GraphicsContext, _ random: inout SeededRandom,
        x: CGFloat, y: CGFloat, height h: CGFloat, color: Color
    ) {
        let w = h * (0.05 + random.next() * 0.048)
        context.fill(Path(CGRect(x: x - 0.45, y: y - h * 0.41, width: 0.9, height: h * 0.44)), with: .color(color))
        oval(&context, x, y - h * 0.55, w, h * 0.48, color, rotation: (random.next() - 0.5) * 0.09)
        for _ in 0..<Int(h.rounded(.up)) {
            let f = random.next()
            oval(&context, x + sin(f * 3.14) * (random.next() * 2 - 1) * w, y - h * (0.12 + f * 0.86), w * 0.4, w * 0.7, color)
        }
    }

    /// A small château: a lit façade, two towers, a pediment, dark windows.
    private func estate(
        _ context: inout GraphicsContext, _ random: inout SeededRandom, at origin: CGPoint, scale: CGFloat, _ p: [Color]
    ) {
        var c = context
        c.translateBy(x: origin.x, y: origin.y)
        c.scaleBy(x: scale, y: scale)
        let dark = p[8], lit = p[12], wall = p[5]
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
            c.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
        }
        for _ in 0..<14 {
            let a = random.next() * 100 - 51
            oval(&c, a, 2, random.next() * 11, 3 + random.next() * 6, p[7])
        }
        for a: CGFloat in [-43, -38, -33, 32, 40, 44] {
            tree(&c, &random, x: a, y: 3 + random.next() * 3, height: 12 + random.next() * 18, color: dark)
        }
        rect(-25, -14, 50, 16, lit)
        rect(-26, -13, 4, 14, wall)
        polygon(&c, [CGPoint(x: -27, y: -14), CGPoint(x: -22, y: -21), CGPoint(x: 20, y: -21), CGPoint(x: 26, y: -14)], dark)
        for a: CGFloat in [-22, 20] {
            rect(a - 4, -18, 9, 20, lit)
            rect(a - 4, -18, 3, 20, wall)
            polygon(&c, [CGPoint(x: a - 6, y: -18), CGPoint(x: a - 2, y: -27), CGPoint(x: a + 2, y: -27), CGPoint(x: a + 7, y: -18)], dark)
            rect(a - 1, -31, 0.8, 5, dark)
            for b: CGFloat in [-14, -8, -3] { rect(a, b, 1.8, 3, dark) }
        }
        var i: CGFloat = -14
        while i < 16 {
            rect(i, -11, 1.3, 3, dark)
            rect(i, -5, 1.4, 5, dark)
            if Int(i) % 8 == -6 || Int(i) % 8 == 2 { rect(i, -23, 1.5, 4, dark) }
            i += 4
        }
        rect(-7, -15, 14, 16, lit)
        polygon(&c, [CGPoint(x: -9, y: -15), CGPoint(x: 0, y: -21), CGPoint(x: 9, y: -15)], dark)
        rect(-2, -6, 4, 7, dark)
        oval(&c, 0, -6, 2, 2, dark)
        for a: CGFloat in [-5, 0, 5] { rect(a - 1, -13, 1.7, 3, dark) }
    }

    /// Rows of vines fanning out from a vanishing point, widening as they come near.
    private func vineyard(
        _ context: inout GraphicsContext, _ random: inout SeededRandom,
        ground: (CGFloat) -> CGFloat, focus: CGFloat, color: Color, light: Color, slope: CGFloat
    ) {
        hill(&context, &random, color: color, jitter: 1, ground)
        var path = Path()
        for i in -60...60 {
            let x = focus + CGFloat(i) * 6, dy = ground(x), drift = (x - focus) * 1.85 + slope, depth = height - dy + 20
            if depth <= 0 { continue }
            var left: [CGPoint] = [], right: [CGPoint] = []
            var j: CGFloat = 0
            while j <= depth {
                let t = j / depth, u = x + drift * t + sin(t * 2.7) * 12
                let b = (0.46 + 4.4 * t) * (0.52 + random.next() * 0.7)
                left.append(CGPoint(x: u - b, y: j + dy))
                right.append(CGPoint(x: u + b, y: j + dy))
                j += 1.4
            }
            let points = left + right.reversed()
            path.move(to: points[0])
            for point in points.dropFirst() { path.addLine(to: point) }
            path.closeSubpath()
        }
        context.fill(path, with: .color(light))
    }
}

/// The board's linear congruential generator, so the painting matches it stroke
/// for stroke and never changes from one launch to the next.
private struct SeededRandom {
    var seed: UInt32

    mutating func next() -> CGFloat {
        seed = seed &* 1_664_525 &+ 1_013_904_223
        return CGFloat(seed) / 4_294_967_296
    }
}

#Preview("Card") {
    VStack(spacing: 20) {
        VineyardLandscape(palette: .dusk, layout: .card)
            .frame(height: 280)
            .clipShape(.rect(cornerRadius: 31))
        VineyardLandscape(palette: .morning, layout: .card)
            .frame(height: 280)
            .clipShape(.rect(cornerRadius: 31))
    }
    .padding(18)
}

#Preview("Page") {
    VineyardLandscape(palette: .dusk, layout: .page)
        .frame(height: 419)
        .ignoresSafeArea()
        .frame(maxHeight: .infinity, alignment: .top)
}
