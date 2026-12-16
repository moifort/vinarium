import SwiftUI

/// A painted vineyard under a blue sky: a round pale sun, three far hills, a scene that
/// recalls where the wine comes from (Bordeaux's château on its estuary, Burgundy's walled
/// village, Champagne's chalk slopes, a Provence cove under umbrella pines, the Rhône's
/// terraces over its meander, a Loire château over the river, an Alsace steeple under
/// the Vosges, a Savoie lake under the peaks), then rows of vines in the wine's colours
/// running down to the viewer and a dark hedge in front. A wine from abroad stands in
/// the French scene its land looks like; one whose origin says too little stands in a
/// plain vineyard. Drawn once per scene, layout and size from a fixed seed, so a wine
/// always stands in the same landscape, then kept as an image: scrolling repaints
/// nothing. The page layout frames a bottle standing in the middle, in the same
/// daylight painting in both appearances. The home's card layout is the whole top of
/// the home, sky included, painted in each region's own tones: a dusk in dark
/// appearance, a clear day in light (`HomePainter`).
struct VineyardLandscape: View {
    var scene: Scene = .plain
    var layout: Layout = .card

    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme

    /// The top of the home screen, or the top of a wine's page.
    enum Layout: Hashable { case card, page }

    var body: some View {
        GeometryReader { proxy in
            if let image = Self.image(
                scene: scene, layout: layout, dark: layout == .card && colorScheme == .dark,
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
        let scene: Scene
        let layout: Layout
        let dark: Bool
        let width: Int
        let height: Int
    }

    /// The paintings already made: a few hundred kilobytes each, and only the handful of
    /// scenes a cellar's wines stand in.
    @MainActor private static var painted: [Key: UIImage] = [:]

    @MainActor
    private static func image(scene: Scene, layout: Layout, dark: Bool, size: CGSize, scale: CGFloat) -> UIImage? {
        guard size.width > 0, size.height > 0 else { return nil }
        let key = Key(scene: scene, layout: layout, dark: dark, width: Int(size.width), height: Int(size.height))
        if let image = painted[key] { return image }
        // The home's painter hands back where its random sequence stopped, so the grain
        // laid over the painting goes on from it, as the mockup's does.
        let grain = GrainSeed()
        let renderer = ImageRenderer(
            content: Canvas { context, size in
                switch layout {
                case .page: Painter(scene: scene, layout: layout).paint(in: &context, size: size)
                case .card: grain.seed = HomePainter(scene: scene, dark: dark).paint(in: &context, size: size)
                }
            }
            .frame(width: CGFloat(key.width), height: CGFloat(key.height))
        )
        renderer.scale = scale
        renderer.isOpaque = true
        guard var image = renderer.uiImage else { return nil }
        if let seed = grain.seed, let grained = HomePainter.grained(image, seed: seed) { image = grained }
        painted[key] = image
        return image
    }

    /// Where the painter's random sequence stopped, carried out of the canvas.
    private final class GrainSeed: @unchecked Sendable {
        var seed: UInt32?
    }
}

// MARK: - Scene

extension VineyardLandscape {
    /// Where the wine stands, and the colours of its vines.
    struct Scene: Hashable, Sendable {
        let region: Region
        let vines: Vines

        static let plain = Scene(region: .plain, vines: .red)

        /// The French landscape a wine's origin recalls. A wine from abroad takes the one
        /// its land resembles: Napa or Maipo the Bordeaux estuary, the Douro the Rhône's
        /// terraces, the Wachau the Loire, the Valais the Savoie lakes.
        enum Region: Int, CaseIterable, Sendable {
            case bordeaux, burgundy, champagne, provence, rhone, loire, alsace, savoie
            /// A vineyard with no landmark, when the origin says too little.
            case plain
        }

        /// The vines and the hedge take the wine's colour: deep raspberry for a red,
        /// fresh greens for a white, sea greens and blues for a sparkling wine, coral for
        /// a rosé.
        enum Vines: Int, Sendable {
            case red, white, sparkling, rosé

            init(_ tint: WineTint) {
                self = switch tint {
                case .white: .white
                case .sparkling: .sparkling
                case .rosé: .rosé
                case .red, .other: .red
                }
            }
        }

        /// The top of the home's sky, which runs on above the painting up the screen.
        func homeSky(dark: Bool) -> Color { Color(hex: HomePainter.tones(of: region)[dark ? 0 : 15]) }

        /// The scene of a wine, from what it says of its origin: its appellation, its
        /// region, its name, then the family of its label. Only a wine has a land; any
        /// other drink stands in the plain vineyard.
        static func of(
            beverageType: BeverageType,
            subtype: BeverageSubtype?,
            color: WineColor?,
            appellation: String? = nil,
            region: String? = nil,
            name: String? = nil,
            family: BottleArtwork.LabelFamily? = nil
        ) -> Scene {
            let vines = Vines(WineTint(beverageType: beverageType, subtype: subtype, color: color))
            guard beverageType == .wine else { return Scene(region: .plain, vines: vines) }
            for text in [appellation, region, name].compactMap(\.self) {
                if let match = Region.matching(text) { return Scene(region: match, vines: vines) }
            }
            return Scene(region: family.flatMap(Region.init(family:)) ?? .plain, vines: vines)
        }
    }
}

extension VineyardLandscape.Scene.Region {
    /// The places each landscape stands for, written without accents nor hyphens: French
    /// appellations and regions first, then the lands abroad that look like them.
    private static let places: [(Self, [String])] = [
        (.bordeaux, [
            "bordeaux", "bordelais", "medoc", "haut medoc", "margaux", "pauillac", "saint julien",
            "saint estephe", "saint emilion", "st emilion", "pomerol", "graves", "pessac leognan",
            "sauternes", "barsac", "entre deux mers", "fronsac", "listrac", "moulis", "blaye",
            "cotes de bourg", "castillon", "bergerac", "monbazillac", "pecharmant", "cahors",
            "buzet", "napa", "napa valley", "sonoma", "maipo", "colchagua", "coonawarra",
            "margaret river",
        ]),
        (.burgundy, [
            "bourgogne", "burgundy", "chablis", "meursault", "puligny montrachet",
            "chassagne montrachet", "montrachet", "beaune", "cote de beaune", "pommard", "volnay",
            "nuits saint georges", "cote de nuits", "gevrey chambertin", "chambertin",
            "chambolle musigny", "vosne romanee", "morey saint denis", "clos de vougeot", "corton",
            "aloxe corton", "savigny les beaune", "santenay", "mercurey", "givry", "rully",
            "montagny", "macon", "maconnais", "pouilly fuisse", "saint veran", "marsannay", "fixin",
            "irancy", "beaujolais", "morgon", "fleurie", "moulin a vent", "julienas", "brouilly",
            "chiroubles", "chenas", "regnie", "saint amour", "piemont", "piemonte", "piedmont",
            "barolo", "barbaresco", "langhe", "roero", "willamette", "willamette valley", "oregon",
            "rioja",
        ]),
        (.champagne, [
            "champagne", "franciacorta", "penedes", "cava", "sussex", "kent",
        ]),
        (.provence, [
            "provence", "cotes de provence", "bandol", "cassis", "bellet", "coteaux d aix",
            "les baux de provence", "corse", "corsica", "vin de corse", "ajaccio", "patrimonio",
            "calvi", "sartene", "porto vecchio", "figari", "la clape", "picpoul de pinet",
            "languedoc", "sardaigne", "sardegna", "sardinia", "istrie", "istria", "santorin",
            "santorini",
        ]),
        (.rhone, [
            "rhone", "cotes du rhone", "vallee du rhone", "cote rotie", "condrieu", "hermitage",
            "crozes hermitage", "saint joseph", "cornas", "saint peray", "chateauneuf du pape",
            "gigondas", "vacqueyras", "rasteau", "cairanne", "lirac", "tavel", "ventoux",
            "luberon", "costieres de nimes", "grignan les adhemar", "vinsobres",
            "beaumes de venise", "roussillon", "cotes du roussillon", "collioure", "banyuls",
            "maury", "minervois", "corbieres", "fitou", "saint chinian", "faugeres",
            "pic saint loup", "douro", "porto", "priorat", "priorato", "barossa",
            "barossa valley", "mclaren vale",
        ]),
        (.loire, [
            "loire", "val de loire", "sancerre", "pouilly fume", "menetou salon", "quincy",
            "reuilly", "vouvray", "montlouis", "chinon", "bourgueil", "saint nicolas de bourgueil",
            "saumur", "saumur champigny", "anjou", "savennieres", "coteaux du layon", "bonnezeaux",
            "quarts de chaume", "muscadet", "touraine", "cheverny", "valencay", "jasnieres",
            "wachau", "kamptal", "kremstal", "marlborough", "franken",
        ]),
        (.alsace, [
            "alsace", "elsass", "lorraine", "cotes de toul", "moselle", "mosel", "saar", "ruwer",
            "rheingau", "pfalz", "tokaj", "tokaji", "moravie", "moravia",
        ]),
        (.savoie, [
            "savoie", "vin de savoie", "savoy", "apremont", "chignin", "abymes", "jongieux",
            "crepy", "seyssel", "jura", "cotes du jura", "arbois", "chateau chalon", "bugey",
            "cerdon", "valais", "wallis", "fendant", "mendoza", "uco", "trentin", "trentino",
            "alto adige", "sudtirol",
        ]),
    ]

    /// Every place, the longest first, so "Pouilly-Fumé" is read before a shorter name
    /// inside it.
    private static let lookup: [(String, Self)] = places
        .flatMap { region, names in names.map { (" \($0) ", region) } }
        .sorted { $0.0.count > $1.0.count }

    /// The landscape a free text names, if any: whole words only, case and accents
    /// ignored.
    static func matching(_ text: String) -> Self? {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
        let words = folded.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        let padded = " " + String(words).split(separator: " ").joined(separator: " ") + " "
        return lookup.first { padded.contains($0.0) }?.1
    }

    /// The landscape a label's family recalls, when nothing written names a place.
    init?(family: BottleArtwork.LabelFamily) {
        switch family {
        case .chateau: self = .bordeaux
        case .burgundy: self = .burgundy
        case .champagne, .sparkling: self = .champagne
        case .provence: self = .provence
        case .rhone, .portugal: self = .rhone
        case .loire: self = .loire
        case .alsace, .germany: self = .alsace
        default: return nil
        }
    }

    /// The sky the scene stands under: the plain vineyard borrows the Loire's clear one.
    var skyIndex: Int { self == .plain ? 5 : rawValue }
}

/// The painting's colours, as the board's mockup spells them.
enum Palette {
    /// Per scene: sky top, sky middle, horizon, three far hills, then the dark ink of the
    /// buildings and trees.
    static let skies: [[UInt32]] = [
        [0x6DAFF2, 0xC6DEFE, 0xFFAD9D, 0xC299CB, 0xB36A9C, 0x8C4F83, 0x5D3361],
        [0x60B6F0, 0xC8EDFF, 0xFFD597, 0xA297CD, 0x7669A5, 0x585482, 0x343759],
        [0x7EC3F4, 0xC7F1FF, 0xFFF2BC, 0x7ABACF, 0x5186A7, 0x376992, 0x253960],
        [0x49ADF0, 0xB1E4FF, 0xFFBF9B, 0x9C91C5, 0x6765AD, 0x53549D, 0x292D62],
        [0x659EF0, 0xD3E2FF, 0xFFAB7B, 0xC88BAD, 0xA55A86, 0x763E6B, 0x542452],
        [0x63BBFA, 0xC2EEFF, 0xFFEDB9, 0x83B2CC, 0x5794A1, 0x35657B, 0x15445B],
        [0x72BBFA, 0xC9ECFF, 0xFFCA7E, 0x988FCB, 0x7B6ABB, 0x52559B, 0x2D3564],
        [0x408EEE, 0xBCEAFF, 0xFFF1D2, 0x839ED4, 0x587FBB, 0x365D98, 0x243866],
    ]

    /// Per wine colour: the far rows, the near rows' light, the near rows, the hedge, and
    /// the light between the far rows.
    static let vines: [[UInt32]] = [
        [0xEB6179, 0xA62350, 0x60113F, 0x290F31, 0xFFA782],
        [0x96C440, 0x318457, 0x09594B, 0x09323E, 0xFFDE6F],
        [0x90C96A, 0x31947B, 0x116070, 0x122F55, 0xFFEA97],
        [0xFF835F, 0xCF435F, 0x852E68, 0x3C2053, 0xFFD49A],
    ]

    /// Per scene, the water of its river, lake or sea.
    static let water: [UInt32] = [0x46A7C7, 0x60CBD5, 0x6DA3C6, 0x00AFC8, 0x439BB9, 0x43B3CD, 0x57A7B9, 0x17ACC5]
}

extension Color {
    /// A colour written as `0xRRGGBB` with an alpha out of 255, as the mockup's `#rrggbbaa`.
    init(hex: UInt32, alpha: Int) {
        self = Color(hex: hex).opacity(Double(alpha) / 255)
    }
}

// MARK: - Painting

/// The wine page's painting, in the mockup's drawing space (402 × 406), stretched to
/// the frame it is given. The home's is `HomePainter`.
private struct Painter {
    let scene: VineyardLandscape.Scene
    let layout: VineyardLandscape.Layout

    private var detail: Bool { layout == .page }
    private var W: CGFloat { 402 }
    private var H: CGFloat { detail ? 406 : 290 }

    /// The palette as the mockup indexes it: sky (0 to 2), sun (3), far hills (4 to 6),
    /// vines (7 to 11), lit walls (12).
    private var p: [Color] {
        let sky = Palette.skies[scene.region.skyIndex]
        let vines = Palette.vines[scene.vines.rawValue]
        return (Array(sky[0..<3]) + [0xFFF2AD] + Array(sky[3..<6]) + vines + [0xFFF0C8]).map { Color(hex: $0) }
    }

    private var ink: Color { Color(hex: Palette.skies[scene.region.skyIndex][6]) }
    private var inkHex: UInt32 { Palette.skies[scene.region.skyIndex][6] }
    private var light: Color { Color(hex: 0xFFF1CF) }
    private var water: Color { Color(hex: Palette.water[scene.region.skyIndex]) }

    // Scene geometry: the horizon, the landmark's place, the sun.
    private var h: CGFloat { detail ? 213 : 182 }
    /// The sky's own horizon, for the haze, the clouds and the birds, which stay up.
    private var skyLine: CGFloat { detail ? 213 : 182 }
    private var tx: CGFloat { detail ? 78 : 184 }
    /// On a card the sun stands high, beside the state's capsule and left of the
    /// bottle's neck, clear of the title under it.
    private var sun: CGPoint { detail ? CGPoint(x: 298, y: 146) : CGPoint(x: 268, y: 33) }
    private var sunRadius: CGFloat { detail ? 35 : 21 }

    func paint(in context: inout GraphicsContext, size: CGSize) {
        let W = self.W, H = self.H, h = self.h, skyLine = self.skyLine, detail = self.detail, sun = self.sun, inkHex = self.inkHex
        let scaleX = size.width / W, scaleY = size.height / H
        context.scaleBy(x: scaleX, y: scaleY)
        let r = scene.region.rawValue
        var random = SeededRandom(seed: UInt32(1046 + 300 * r))
        var c = Canvas2D(context: context, width: W, height: H)
        let p = self.p

        // The sky, the sun's glow, the haze and a few clouds.
        c.rect(0, 0, W, H, gradient: c.vertical(0, h + 28, [(0, p[0]), (0.47, p[1]), (1, p[2])]))
        c.context.fill(
            Path(CGRect(x: 0, y: 0, width: W, height: H)),
            with: .radialGradient(
                Gradient(colors: [Color(hex: 0xFFF7BF, alpha: 0xC4), Color(hex: 0xFFECAF, alpha: 0)]),
                center: sun, startRadius: 0, endRadius: 104
            )
        )
        for _ in 0..<48 {
            let x = random.next() * W, y = skyLine - 80 + random.next() * 65
            let a = random.next() * 35, b = random.next() * 0.95
            c.oval(x, y, a, b, Color(hex: 0xFFF7EC, alpha: 0x6A), rotation: -0.027)
        }
        c.cloud(43, skyLine - 56, detail ? 0.78 : 0.48)
        c.cloud(357, skyLine - 30, 0.52)
        c.cloud(110, skyLine - 48, 0.4)
        // Round on screen whatever the frame's proportions: the painting is stretched to
        // its frame, so the sun's height is corrected for it.
        c.oval(sun.x, sun.y, sunRadius, sunRadius * scaleX / scaleY, p[3])
        // A few birds.
        for i in 0..<4 {
            let fi = CGFloat(i)
            let x = detail ? 109 + fi * 10 : 232 + fi * 6
            let y = (detail ? skyLine - 86 : skyLine - 40) + sin(fi * 1.6) * 6
            let s = random.next() * 2 + 1
            c.line([(x - s, y - 1), (x - 0.4, y - 0.5), (x, y + 0.6), (x + s * 0.4, y - 0.6), (x + s * 1.3, y - 1.6)],
                   Color(hex: inkHex, alpha: 0x88), 0.8)
        }

        // The far hills.
        let extra: CGFloat = detail ? 0 : 12
        let rf = CGFloat(r)
        for i in 0..<3 {
            let fi = CGFloat(i)
            let amplitude = 9 + CGFloat(r % 3) * 3
            let f: (CGFloat) -> CGFloat = { x in
                let wave = amplitude * sin(x / 48 + fi * 1.35 + rf) + cos(x / 24 + fi * 40) * 4
                return h + extra + fi * 13 - 6 + wave + sin(x / 10 + 5 * fi) * 2 + cos(x / 5)
            }
            c.hill(&random, f, p[4 + i], jitter: 1.6)
            if i == 2 { c.shrubs(&random, f, p[6], depth: 4) }
        }

        var field: (CGFloat) -> CGFloat = { x in h + 76 + 8 * sin(x / 57 + rf) }
        let near: (CGFloat) -> CGFloat = { x in H - 62 + 19 * sin((x - 114) / 77 + rf * 0.8) + cos(x / 37) * 4 }

        if scene.region != .plain {
            field = landmark(scene.region, &c, &random, field: field)
        }

        // The vines: far rows in the light, near rows in the wine's colours.
        let clamp: (CGFloat) -> CGFloat = { x in min(field(x), H - 21) }
        let far = Color(hex: Palette.vines[scene.vines.rawValue][4], alpha: 0xBC)
        c.vineyard(&random, clamp, focus: detail ? 235 : 161, p[7], light: far, slope: -52 + rf * 8)
        let base: (CGFloat) -> CGFloat = { x in max(near(x), clamp(x) + 12) }
        c.vineyard(&random, base, focus: detail ? 85 : 55, p[9], light: p[8], slope: r % 2 == 1 ? 109 : 154)
        if scene.region == .burgundy || scene.region == .champagne {
            // The low stone walls between the plots.
            let wall = stride(from: CGFloat(0), to: W, by: 2).map { ($0, base($0) + 1) }
            c.line(wall, Color(hex: scene.region == .burgundy ? 0xE49556 : 0xFBEEC6), 3)
            c.line(wall, p[9], 0.6)
        }
        for _ in 0..<24 {
            let x = random.next() * W, y = base(x) + 4
            if x < 28 || x > W - 45 { c.tree(&random, x, y, random.next() * 42 + 10, p[9]) }
        }

        // The hedge in front, darkening the painting's foot.
        var x: CGFloat = 0
        while x < W {
            let y = H - (detail ? 20 : 9) - pow((x - W * 0.46) / (W * 0.54), 2) * 28
            c.oval(x, y + random.next() * 9, 4, random.next() * 8, p[10])
            c.rect(x, y + 6, 2, H - y, p[10])
            x += 1.1
        }
        let hedge = Palette.vines[scene.vines.rawValue][3]
        c.rect(0, H - 74, W, 74, gradient: c.vertical(H - 74, H, [
            (0, Color(hex: hedge, alpha: 0)), (1, Color(hex: hedge, alpha: detail ? 0x80 : 0xEF)),
        ]))
    }

    /// The scene's landmark, between the far hills and the vines; returns the ground the
    /// far rows of vines start from.
    private func landmark(
        _ region: VineyardLandscape.Scene.Region, _ c: inout Canvas2D, _ random: inout SeededRandom,
        field: @escaping (CGFloat) -> CGFloat
    ) -> (CGFloat) -> CGFloat {
        let h = self.h, tx = self.tx, H = self.H, W = self.W, p = self.p
        let ink = self.ink, light = self.light, detail = self.detail, water = self.water, sun = self.sun, inkHex = self.inkHex
        switch region {
        case .bordeaux:
            // A château on the bank of the estuary, a sail on the water.
            c.waterline(&random, y: h + 30, depth: 52, top: Color(hex: 0xFFC399), water: water, sunX: sun.x)
            let bank: (CGFloat) -> CGFloat = { x in h + 51 + 21 * sin((x - tx) / 99 - 1.6) + cos(x / 34) * 2 }
            c.band(&random, bank, Color(hex: 0x822656), depth: 4)
            c.estate(&random, tx, bank(tx) - 1, detail ? 1.12 : 0.9, ink: ink, lit: p[12], ground: p[6])
            for i in 0..<5 {
                let x = tx + 61 + CGFloat(i) * 7
                c.tree(&random, x, bank(x), 16 + random.next() * 19, ink)
            }
            c.sail(detail ? 305 : 88, h + 41, 0.75, ink: ink)
            return { x in h + 67 + 12 * sin(x / 75 + 3) }
        case .burgundy:
            // Walled plots on the slope, a village of tiled roofs round its steeple.
            let bump: (CGFloat) -> CGFloat = { x in h + 32 - sin(x / 67) * 17 + cos(x / 44) * 8 }
            c.band(&random, bump, Color(hex: 0x627E5D))
            c.vineyard(&random, { bump($0) + 3 }, focus: 310, Color(hex: 0x759B57), light: Color(hex: 0xF4BE56), slope: -40)
            let bank: (CGFloat) -> CGFloat = { x in h + 54 + 14 * sin((x - tx) / 62 - 1.6) }
            c.band(&random, bank, Color(hex: 0x406545), depth: 6)
            c.village(&random, tx, bank(tx) - 7, detail ? 1.1 : 0.87, roof: Color(hex: 0xA34430), ground: p[6], ink: ink, light: light)
            return { x in h + 77 + 13 * sin((x - 64) / 68) }
        case .champagne:
            // Chalk slopes, a church among the trees.
            let crest: (CGFloat) -> CGFloat = { x in h + 30 + 12 * sin((x - tx) / 84 - 2) }
            c.band(&random, crest, Color(hex: 0x4E8C79))
            c.vineyard(&random, crest, focus: tx + 90, Color(hex: 0x70AC72), light: Color(hex: 0xF5E599), slope: 10)
            let f: (CGFloat) -> CGFloat = { x in h + 63 - 19 * cos((x - tx) / 71) }
            c.band(&random, f, Color(hex: 0x2A645D), depth: 7)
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
            return { x in h + 70 + 12 * cos(x / 46) }
        case .provence:
            // A cove between headlands, sails, a village and umbrella pines.
            let y = h + (detail ? 5 : 23)
            c.waterline(&random, y: y, depth: H - y, top: Color(hex: 0x8DE1E0), water: water, sunX: sun.x)
            for i in 0..<2 {
                let dx = CGFloat(i) * 36
                c.polygon([
                    (0, y - (detail ? 54 : 25) + dx), (39, y - 31 + dx * 0.6), (88, y - 24 + dx * 0.5),
                    (105, y - 10 + dx * 0.5), (175 - dx, y + 3 + dx * 0.5), (0, y + 3 + dx * 0.5),
                ], p[5 + i])
            }
            c.polygon([(W, y - 30), (W - 42, y - 22), (W - 52, y - 8), (W - 89, y - 4), (W - 110, y + 6), (W, y + 6)], Color(hex: 0x5358A2))
            c.sail(279, y + 36, 1.22, ink: ink)
            c.sail(245, y + 25, 0.65, ink: ink)
            c.sail(130, y + 23, 0.62, ink: ink)
            let f: (CGFloat) -> CGFloat = { x in h + 62 - 24 * cos((x - tx) / 55) + 7 * cos(x / 19) }
            c.band(&random, f, Color(hex: 0x277467), depth: 6)
            c.village(&random, tx, f(tx) - 2, 0.73, roof: Color(hex: 0xC84C2A), ground: p[6], ink: ink, light: light, spire: false)
            let pineX: CGFloat = detail ? 34 : 60
            c.pine(&random, pineX, f(pineX) + 14, detail ? 1.22 : 0.82, umbrella: true, ink: ink)
            c.pine(&random, 379, f(379) + 28, 1.43, umbrella: true, ink: ink)
            return { x in h + 89 + 12 * sin(x / 51) }
        case .rhone:
            // Terraced slopes over the river's meander, a tower on the crest.
            let riverX: CGFloat = detail ? 277 : 246
            for i in 0..<2 {
                let fi = CGFloat(i)
                let f: (CGFloat) -> CGFloat = { x in
                    h + (detail ? 9 : 27) + 28 * fi - 38 * cos((x - 12) / 81 + fi * 0.34) + cos(x / 24) * 6
                }
                c.band(&random, f, Color(hex: i == 1 ? 0x91325B : 0xC6606A))
                for j in 0..<6 {
                    let terrace = stride(from: CGFloat(0), to: W, by: 3).map { ($0, f($0) + 6 + CGFloat(j) * 5) }
                    c.line(terrace, Color(hex: 0xFFB476, alpha: 0xB3), 1.8)
                }
            }
            let yy = h + (detail ? 38 : 29)
            var river = Path()
            river.move(to: CGPoint(x: riverX - 32, y: yy))
            river.addCurve(to: CGPoint(x: riverX - 89, y: yy + 87), control1: CGPoint(x: riverX + 130, y: yy + 7), control2: CGPoint(x: riverX - 112, y: yy + 32))
            river.addLine(to: CGPoint(x: riverX + 53, y: yy + 87))
            river.addCurve(to: CGPoint(x: riverX - 32, y: yy), control1: CGPoint(x: riverX - 72, y: yy + 53), control2: CGPoint(x: riverX + 151, y: yy + 3))
            c.context.fill(river, with: .color(Color(hex: 0x73D7EB)))
            let crest: (CGFloat) -> CGFloat = { x in
                h + 60 - 37 * cos((x - tx) / 62) + (detail ? 0 : 21 * sin((x - 173) / 52))
            }
            c.band(&random, crest, Color(hex: 0x632042))
            let top = crest(tx)
            c.rect(tx - 7, top - 27, 16, 30, Color(hex: 0xF3A268))
            c.rect(tx + 3, top - 27, 7, 30, Color(hex: 0xBA5342))
            for i in stride(from: CGFloat(-7), to: 8, by: 5) { c.rect(tx + i, top - 30, 3, 4, Color(hex: 0xFFCC7C)) }
            c.rect(tx - 3, top - 21, 3, 5, ink)
            c.tree(&random, tx + 18, top + 3, 37, ink)
            return { x in crest(x) + 15 }
        case .loire:
            // A white château over the wide river, its arches in the water.
            let y = h + 38
            c.waterline(&random, y: y, depth: H - y, top: Color(hex: 0xBCF4E3), water: water, sunX: sun.x)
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
            c.sail(detail ? 315 : 74, y + 25, 0.91, ink: ink)
            return { x in h + 91 + 12 * sin(x / 62 + 1) }
        case .alsace:
            // Pine-dark foothills, a village round its steeple.
            for i in 0..<2 {
                let fi = CGFloat(i)
                let f: (CGFloat) -> CGFloat = { x in
                    h + (detail ? -5 : 13) + fi * 29 - 27 * sin(x / 64 + fi * 3) - 11 * cos(x / 43)
                }
                c.band(&random, f, Color(hex: i == 1 ? 0x427677 : 0x576C9E), depth: 6)
                for _ in 0..<88 {
                    let x = random.next() * W
                    c.pine(&random, x, f(x) + 4, 0.09 + random.next() * 0.21, ink: ink)
                }
            }
            let f: (CGFloat) -> CGFloat = { x in h + 62 - 14 * cos((x - tx) / 69) }
            c.band(&random, f, Color(hex: 0x3A6554), depth: 4)
            c.village(&random, tx, f(tx) - 5, 1.31, roof: Color(hex: 0xAF3531), ground: p[6], ink: ink, light: light)
            return { x in h + 80 + 16 * sin(x / 57 + 1) }
        case .savoie:
            // Snowy peaks over a lake, a chalet among the pines.
            c.mountain(350, h - 67, 116, p[4], ink: inkHex)
            c.mountain(137, h - (detail ? 34 : 10), 93, Color(hex: 0x73A4CD), ink: inkHex)
            c.mountain(61, h - (detail ? 58 : 12), 100, Color(hex: 0x6692C5), ink: inkHex)
            c.mountain(233, h - (detail ? 23 : 9), 75, Color(hex: 0x416BB2), ink: inkHex)
            let shore: (CGFloat) -> CGFloat = { x in h + 46 - 20 * cos(x / 74) }
            c.band(&random, shore, Color(hex: 0x255480))
            c.waterline(&random, y: h + 51, depth: H - h - 51, top: Color(hex: 0xA0F4E6), water: water, sunX: sun.x)
            c.sail(270, h + 67, 0.67, ink: ink)
            let f: (CGFloat) -> CGFloat = { x in h + 87 - 22 * cos((x - tx) / 63) }
            c.band(&random, f, Color(hex: 0x226961))
            c.house(tx, f(tx) + 3, 31, 13, roof: Color(hex: 0x6B3235), ink: ink, light: light)
            for x: CGFloat in [12, 22, 32, 55, 322, 350, 377, 385, 401] {
                c.pine(&random, x, f(x) + 10, 0.46 + random.next() * 0.82, ink: ink)
            }
            return { x in f(x) + 22 }
        case .plain:
            return field
        }
    }
}

// MARK: - Shapes

/// The mockup's canvas helpers over a graphics context, in its drawing space.
struct Canvas2D {
    var context: GraphicsContext
    let width: CGFloat
    let height: CGFloat

    func vertical(_ y1: CGFloat, _ y2: CGFloat, _ stops: [(CGFloat, Color)]) -> GraphicsContext.Shading {
        .linearGradient(
            Gradient(stops: stops.map { .init(color: $0.1, location: $0.0) }),
            startPoint: CGPoint(x: 0, y: y1), endPoint: CGPoint(x: 0, y: y2)
        )
    }

    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        context.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
    }

    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, gradient: GraphicsContext.Shading) {
        context.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: gradient)
    }

    func oval(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat, _ color: Color, rotation: CGFloat = 0) {
        let path = Path(ellipseIn: CGRect(x: -a, y: -b, width: 2 * a, height: 2 * b))
            .applying(CGAffineTransform(rotationAngle: rotation).concatenating(CGAffineTransform(translationX: x, y: y)))
        context.fill(path, with: .color(color))
    }

    func polygon(_ points: [(CGFloat, CGFloat)], _ color: Color) {
        guard let first = points.first else { return }
        var path = Path()
        path.move(to: CGPoint(x: first.0, y: first.1))
        for point in points.dropFirst() { path.addLine(to: CGPoint(x: point.0, y: point.1)) }
        path.closeSubpath()
        context.fill(path, with: .color(color))
    }

    func line(_ points: [(CGFloat, CGFloat)], _ color: Color, _ width: CGFloat) {
        guard let first = points.first else { return }
        var path = Path()
        path.move(to: CGPoint(x: first.0, y: first.1))
        for point in points.dropFirst() { path.addLine(to: CGPoint(x: point.0, y: point.1)) }
        context.stroke(path, with: .color(color), lineWidth: width)
    }

    func cloud(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        var c = context
        c.translateBy(x: x, y: y)
        c.scaleBy(x: s, y: s)
        var path = Path()
        path.move(to: CGPoint(x: -57, y: 0))
        path.addQuadCurve(to: CGPoint(x: -37, y: -5), control: CGPoint(x: -49, y: -6))
        path.addCurve(to: CGPoint(x: -23, y: -10), control1: CGPoint(x: -34, y: -12), control2: CGPoint(x: -29, y: -14))
        path.addCurve(to: CGPoint(x: 3, y: -17), control1: CGPoint(x: -14, y: -29), control2: CGPoint(x: -3, y: -23))
        path.addCurve(to: CGPoint(x: 21, y: -10), control1: CGPoint(x: 13, y: -18), control2: CGPoint(x: 17, y: -15))
        path.addCurve(to: CGPoint(x: 38, y: -5), control1: CGPoint(x: 28, y: -11), control2: CGPoint(x: 32, y: -10))
        path.addQuadCurve(to: CGPoint(x: 57, y: 0), control: CGPoint(x: 45, y: -6))
        path.closeSubpath()
        c.fill(path, with: .linearGradient(
            Gradient(colors: [Color(hex: 0xFFFDF3, alpha: 0xB3), Color(hex: 0xFFEDE6, alpha: 0x66)]),
            startPoint: CGPoint(x: 0, y: -23), endPoint: CGPoint(x: 0, y: 1)
        ))
    }

    func hill(_ random: inout SeededRandom, _ ground: (CGFloat) -> CGFloat, _ color: Color, jitter: CGFloat = 1) {
        var points: [(CGFloat, CGFloat)] = [(0, height)]
        var x: CGFloat = 0
        while x <= width {
            points.append((x, ground(x) + random.next() * jitter))
            x += 1
        }
        points.append((width, height))
        polygon(points, color)
    }

    func shrubs(_ random: inout SeededRandom, _ ground: (CGFloat) -> CGFloat, _ color: Color, depth: CGFloat = 3) {
        var path = Path()
        for _ in 0..<256 {
            let x = random.next() * width
            let a = random.next() * 5, b = random.next() * depth
            path.addEllipse(in: CGRect(x: x - a, y: ground(x) + 1 - b, width: 2 * a, height: 2 * b))
        }
        context.fill(path, with: .color(color))
    }

    /// A hill with its brush along the crest.
    func band(_ random: inout SeededRandom, _ ground: (CGFloat) -> CGFloat, _ color: Color, depth: CGFloat = 4) {
        hill(&random, ground, color)
        shrubs(&random, ground, color, depth: depth)
    }

    func tree(_ random: inout SeededRandom, _ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ color: Color) {
        let w = h * (0.05 + random.next() * 0.048)
        rect(x - 0.45, y - h * 0.41, 0.9, h * 0.44, color)
        oval(x, y - h * 0.55, w, h * 0.48, color, rotation: (random.next() - 0.5) * 0.09)
        for _ in 0..<Int(h.rounded(.up)) {
            let f = random.next()
            oval(x + sin(f * 3.14) * (random.next() * 2 - 1) * w, y - h * (0.12 + f * 0.86), w * 0.4, w * 0.7, color)
        }
    }

    /// Rows of vines fanning out from a vanishing point, widening as they come near.
    func vineyard(
        _ random: inout SeededRandom, _ ground: (CGFloat) -> CGFloat, focus: CGFloat,
        _ color: Color, light: Color, slope: CGFloat
    ) {
        hill(&random, ground, color)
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

    /// A small château: a lit façade, two towers, a pediment, dark windows.
    func estate(
        _ random: inout SeededRandom, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat,
        ink dark: Color, lit: Color, ground: Color
    ) {
        var c = self
        c.context.translateBy(x: x, y: y)
        c.context.scaleBy(x: s, y: s)
        let wall = Color(hex: 0xD87A63)
        for _ in 0..<14 {
            let a = random.next() * 100 - 51
            c.oval(a, 2, random.next() * 11, 3 + random.next() * 6, ground)
        }
        for a: CGFloat in [-43, -38, -33, 32, 40, 44] {
            c.tree(&random, a, 3 + random.next() * 3, 12 + random.next() * 18, dark)
        }
        c.rect(-25, -14, 50, 16, lit)
        c.rect(-26, -13, 4, 14, wall)
        c.polygon([(-27, -14), (-22, -21), (20, -21), (26, -14)], dark)
        for a: CGFloat in [-22, 20] {
            c.rect(a - 4, -18, 9, 20, lit)
            c.rect(a - 4, -18, 3, 20, wall)
            c.polygon([(a - 6, -18), (a - 2, -27), (a + 2, -27), (a + 7, -18)], dark)
            c.rect(a - 1, -31, 0.8, 5, dark)
            for b: CGFloat in [-14, -8, -3] { c.rect(a, b, 1.8, 3, dark) }
        }
        var i = -14
        while i < 16 {
            let fi = CGFloat(i)
            c.rect(fi, -11, 1.3, 3, dark)
            c.rect(fi, -5, 1.4, 5, dark)
            if i % 8 == -6 || i % 8 == 2 { c.rect(fi, -23, 1.5, 4, dark) }
            i += 4
        }
        c.rect(-7, -15, 14, 16, lit)
        c.polygon([(-9, -15), (0, -21), (9, -15)], dark)
        c.rect(-2, -6, 4, 7, dark)
        c.oval(0, -6, 2, 2, dark)
        for a: CGFloat in [-5, 0, 5] { c.rect(a - 1, -13, 1.7, 3, dark) }
    }

    /// A house: a lit wall, its shaded side, a roof and a row of windows.
    func house(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat, _ b: CGFloat, roof: Color, ink: Color, light: Color) {
        rect(x - d / 2, y - b, d, b, light)
        rect(x - d / 2, y - b, d * 0.31, b, Color(hex: 0xD58A70))
        polygon([(x - d * 0.57, y - b), (x - d * 0.25, y - b - 4), (x + d * 0.32, y - b - 4), (x + d * 0.55, y - b)], roof)
        var i: CGFloat = 0
        while i < d / 4 {
            rect(x - d * 0.34 + i * 3.4, y - b + 2, 1.05, 2, ink)
            i += 1
        }
        rect(x + d * 0.12, y - 3.5, 1.7, 3.8, ink)
    }

    /// A village of houses round a steeple, in its gardens.
    func village(
        _ random: inout SeededRandom, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat,
        roof: Color, ground: Color, ink: Color, light: Color, spire: Bool = true
    ) {
        var c = self
        c.context.translateBy(x: x, y: y)
        c.context.scaleBy(x: s, y: s)
        for _ in 0..<25 {
            let u = random.next() * 90 - 45
            c.oval(u, abs(u) * 0.18, 7, 5 + random.next() * 9, ground)
        }
        for _ in 0..<18 {
            let u = random.next() * 75 - 38
            let d = 7 + random.next() * 9, b = 5 + random.next() * 8
            c.house(u, abs(u) * 0.27 - 3, d, b, roof: roof, ink: ink, light: light)
        }
        if spire {
            c.rect(-5, -28, 10, 26, light)
            c.rect(-5, -28, 3, 26, Color(hex: 0xD48C69))
            c.polygon([(-7, -28), (0, -51), (7, -28)], ink)
            c.rect(-1, -25, 2, 6, ink)
            c.oval(0, -14, 2, 2, ink)
            c.rect(-0.5, -54, 1, 5, ink)
        }
        for i in stride(from: CGFloat(-38), through: 32, by: 10) {
            let yy = 6 + abs(i) * 0.16 + random.next() * 6
            let d = 9 + random.next() * 9, b = 8 + random.next() * 6
            let tile = random.next() < 0.4 ? Color(hex: 0xEF7841) : roof
            c.house(i, yy, d, b, roof: tile, ink: ink, light: light)
        }
    }

    /// A pine: tall and narrow, or the wide umbrella of the Mediterranean.
    func pine(_ random: inout SeededRandom, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, umbrella: Bool = false, ink: Color) {
        if umbrella {
            line([(x, y), (x - 3 * s, y - 27 * s), (x + 3 * s, y - 60 * s)], ink, 3 * s)
            for _ in 0..<10 {
                let a = random.next() * 43 - 23
                line([(x - 3 * s, y - 29 * s), (x + a * s, y - (55 - abs(a) * 0.3) * s)], ink, 1.35 * s)
                let rx = (11 + random.next() * 7) * s, ry = (6 + random.next() * 4) * s
                oval(x + a * s, y - (63 - abs(a) * 0.42) * s, rx, ry, ink)
            }
        } else {
            rect(x - 0.9 * s, y - 44 * s, 1.8 * s, 44 * s, ink)
            for i in 0..<9 {
                let fi = CGFloat(i), u = (3 + fi * 0.82) * s
                polygon([(x - u, y - (35 - fi * 3.95) * s), (x, y - (50 - fi * 3.95) * s), (x + u, y - (35 - fi * 3.95) * s)], ink)
            }
        }
    }

    /// Water from a line down, glittering, brighter under the sun.
    func waterline(
        _ random: inout SeededRandom, y: CGFloat, depth: CGFloat, top: Color, water: Color, sunX: CGFloat,
        deep: Color = Color(hex: 0x287D9F)
    ) {
        rect(0, y, width, depth, gradient: vertical(y, y + depth, [(0, top), (0.36, water), (1, deep)]))
        var glints = Path()
        for _ in 0..<210 {
            let x = random.next() * width, yy = y + random.next() * depth
            glints.addRect(CGRect(x: x, y: yy, width: 1 + random.next() * 14, height: 0.35 + random.next() * 0.48))
        }
        context.fill(glints, with: .color(Color(hex: 0xFFFED6, alpha: 0x91)))
        var sparkle = Path()
        for _ in 0..<70 {
            let x = sunX + random.next() * 66 - 36, yy = y + random.next() * depth
            sparkle.addRect(CGRect(x: x, y: yy, width: random.next() * 12, height: 0.55))
        }
        context.fill(sparkle, with: .color(Color(hex: 0xFFF6B8, alpha: 0xBF)))
    }

    func sail(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, ink: Color) {
        polygon([(x, y), (x, y - 14 * s), (x - 7 * s, y)], Color(hex: 0xFFFBE9))
        polygon([(x + s, y), (x + s, y - 10 * s), (x + 6 * s, y)], Color(hex: 0xFFEAAA))
        line([(x - 8 * s, y + 1), (x + 7 * s, y + 1)], ink, 1)
    }

    /// A peak, its shaded flank and its snow.
    func mountain(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ color: Color, ink: UInt32) {
        let pts: [(CGFloat, CGFloat)] = [
            (x - z * 1.7, y + z), (x - z * 0.83, y + z * 0.55), (x - z * 0.59, y + z * 0.33),
            (x - z * 0.5, y + z * 0.35), (x - z * 0.25, y + z * 0.12), (x - z * 0.18, y + z * 0.15),
            (x, y), (x + z * 0.23, y + z * 0.25), (x + z * 0.33, y + z * 0.21), (x + z * 0.6, y + z * 0.45),
            (x + z * 1.44, y + z), (x + z * 1.44, height), (x - z * 1.7, height),
        ]
        polygon(pts, color)
        polygon([pts[6], pts[7], pts[8], pts[9], pts[10], (x + z * 0.13, y + z * 0.58), (x + z * 0.06, y + z * 0.45), (x - z * 0.15, y + z * 0.5)],
                Color(hex: ink, alpha: 0x55))
        let snow: [(CGFloat, CGFloat)] = Array(pts[2..<10]) + [
            (x + z * 0.34, y + z * 0.32), (x + z * 0.38, y + z * 0.43), (x + z * 0.21, y + z * 0.31),
            (x + z * 0.1, y + z * 0.32), (x, y + z * 0.13), (x - z * 0.03, y + z * 0.31),
            (x - z * 0.16, y + z * 0.38), (x - z * 0.14, y + z * 0.24), (x - z * 0.4, y + z * 0.47),
            (x - z * 0.38, y + z * 0.37),
        ]
        polygon(snow, Color(hex: 0xFFF9EF))
    }
}

/// The mockup's linear congruential generator, so the painting matches it stroke for
/// stroke and never changes from one launch to the next.
struct SeededRandom {
    var seed: UInt32

    mutating func next() -> CGFloat {
        seed = seed &* 1_664_525 &+ 1_013_904_223
        return CGFloat(seed) / 4_294_967_296
    }
}

#Preview("Home") {
    ScrollView {
        VStack(spacing: 12) {
            ForEach(VineyardLandscape.Scene.Region.allCases, id: \.self) { region in
                VineyardLandscape(scene: .init(region: region, vines: .init(rawValue: region.rawValue % 4) ?? .red), layout: .card)
                    .frame(height: HomePainter.height)
            }
        }
    }
}

#Preview("Page") {
    VineyardLandscape(scene: .init(region: .provence, vines: .rosé), layout: .page)
        .frame(height: 419)
        .ignoresSafeArea()
        .frame(maxHeight: .infinity, alignment: .top)
}
