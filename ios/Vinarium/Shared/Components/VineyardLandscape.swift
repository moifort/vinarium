import SwiftUI
import UIKit

/// A painted vineyard under a blue sky: a round pale sun, three far hills, a scene that
/// recalls where the wine comes from (Bordeaux's château on its estuary, Burgundy's walled
/// village, Champagne's chalk slopes, a Provence cove under umbrella pines, the Rhône's
/// terraces over its meander, a Loire château over the river, an Alsace steeple under
/// the Vosges, a Savoie lake under the peaks), then rows of vines in the wine's colours
/// running down to the viewer and a dark hedge in front. A wine from abroad stands in
/// the French scene its land looks like; one whose origin says too little stands in a
/// plain vineyard. Drawn once per scene, layout and size from a fixed seed, so a wine
/// always stands in the same landscape, then kept as an image in memory and on disk:
/// scrolling and pushing pages never block the main thread.
struct VineyardLandscape: View {
    var scene: Scene = .plain
    var layout: Layout = .card

    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    @State private var renderedKey: Key?
    @State private var renderedImage: UIImage?

    /// The top of the home screen, or the top of a wine's page.
    enum Layout: Int, Hashable, Sendable { case card, page }

    var body: some View {
        let dark = layout == .card && colorScheme == .dark
        GeometryReader { proxy in
            let key = Key(
                scene: scene, layout: layout, dark: dark,
                width: Int(proxy.size.width), height: Int(proxy.size.height),
                scale: Int(displayScale.rounded())
            )
            let image = Self.cachedImage(for: key)
                ?? (renderedKey == key ? renderedImage : nil)
                ?? Self.previewImageIfNeeded(for: key)

            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                } else {
                    Self.placeholderGradient(scene: scene, layout: layout, dark: dark)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            .task(id: key) {
                guard key.width > 0, key.height > 0 else { return }
                if let hit = Self.cachedImage(for: key) {
                    renderedKey = key
                    renderedImage = hit
                    return
                }
                let built = await Self.renderAsync(key: key)
                guard !Task.isCancelled, let built else { return }
                renderedKey = key
                renderedImage = built
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Cache

    struct Key: Hashable, Sendable {
        let scene: Scene
        let layout: Layout
        let dark: Bool
        let width: Int
        let height: Int
        let scale: Int

        var filename: String {
            "v2-\(layout.rawValue)-\(scene.region.rawValue)-\(scene.vines.rawValue)-\(dark ? 1 : 0)-\(width)x\(height)@\(scale).jpg"
        }
    }

    /// The paintings already made: kept in memory across screens so reopening or
    /// swiping costs zero milliseconds.
    @MainActor private static var painted: [Key: UIImage] = [:]
    /// Deduplicates concurrent background renders of the same key.
    @MainActor private static var inFlight: [Key: Task<UIImage?, Never>] = [:]

    private static var cacheDirectory: URL {
        URL.cachesDirectory.appending(path: "landscapes", directoryHint: .isDirectory)
    }

    @MainActor
    private static func cachedImage(for key: Key) -> UIImage? {
        painted[key]
    }

    /// Xcode Previews expect a finished painting on the first frame without waiting on a task.
    @MainActor
    private static func previewImageIfNeeded(for key: Key) -> UIImage? {
        guard ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1",
              key.width > 0, key.height > 0
        else { return nil }
        let image = renderOffMain(key: key)
        if let image { painted[key] = image }
        return image
    }

    @MainActor
    private static func renderAsync(key: Key) async -> UIImage? {
        if let hit = painted[key] { return hit }
        if let existing = inFlight[key] { return await existing.value }
        let task = Task.detached(priority: .userInitiated) { () -> UIImage? in
            if let disk = loadFromDisk(key: key) { return disk }
            guard let built = renderOffMain(key: key) else { return nil }
            saveToDisk(built, key: key)
            return built
        }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil
        if let image { painted[key] = image }
        return image
    }

    /// Warm a handful of landscapes in the background so tapping into a wine or
    /// swiping the home carousel hits memory on frame zero.
    @MainActor
    static func prewarm(
        scenes: [(scene: Scene, layout: Layout, dark: Bool, width: Int, height: Int)],
        scale: CGFloat = 3
    ) {
        let intScale = max(1, Int(scale.rounded()))
        for entry in scenes where entry.width > 0 && entry.height > 0 {
            let key = Key(
                scene: entry.scene, layout: entry.layout, dark: entry.dark,
                width: entry.width, height: entry.height, scale: intScale
            )
            guard painted[key] == nil, inFlight[key] == nil else { continue }
            Task { _ = await renderAsync(key: key) }
        }
    }

    private nonisolated static func loadFromDisk(key: Key) -> UIImage? {
        let url = cacheDirectory.appending(path: key.filename)
        guard let data = try? Data(contentsOf: url),
              let image = UIImage(data: data, scale: CGFloat(key.scale))
        else { return nil }
        return image.preparingForDisplay() ?? image
    }

    private nonisolated static func saveToDisk(_ image: UIImage, key: Key) {
        guard let data = image.jpegData(compressionQuality: 0.92) else { return }
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        try? data.write(to: cacheDirectory.appending(path: key.filename), options: .atomic)
    }

    /// Thread-safe pure CoreGraphics render — no SwiftUI ImageRenderer or main-actor stall.
    private nonisolated static func renderOffMain(key: Key) -> UIImage? {
        let scale = CGFloat(max(1, key.scale))
        let pixelW = Int((CGFloat(key.width) * scale).rounded())
        let pixelH = Int((CGFloat(key.height) * scale).rounded())
        guard pixelW > 0, pixelH > 0 else { return nil }

        let bytesPerRow = pixelW * 4
        let totalBytes = bytesPerRow * pixelH
        let rawBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: totalBytes)
        defer { rawBuffer.deallocate() }

        guard let ctx = CGContext(
            data: rawBuffer,
            width: pixelW,
            height: pixelH,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: Canvas2D.colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }

        // Flip to top-left origin matching SwiftUI Canvas coordinate space.
        ctx.translateBy(x: 0, y: CGFloat(pixelH))
        ctx.scaleBy(x: scale, y: -scale)

        let size = CGSize(width: CGFloat(key.width), height: CGFloat(key.height))
        switch key.layout {
        case .page:
            Painter(scene: key.scene, layout: key.layout).paint(in: ctx, size: size)
        case .card:
            let seed = HomePainter(scene: key.scene, dark: key.dark).paint(in: ctx, size: size)
            HomePainter.applyGrain(to: rawBuffer, byteCount: totalBytes, seed: seed)
        }

        guard let cgImage = ctx.makeImage() else { return nil }
        let uiImage = UIImage(cgImage: cgImage, scale: scale, orientation: .up)
        return uiImage.preparingForDisplay() ?? uiImage
    }

    /// Instant lightweight gradient matching the painting's sky and ground while a
    /// first-ever render finishes off the main thread.
    private static func placeholderGradient(scene: Scene, layout: Layout, dark: Bool) -> LinearGradient {
        if layout == .card {
            let t = HomePainter.tones(of: scene.region)
            let top = Color(hex: t[dark ? 0 : 15])
            let mid = Color(hex: t[dark ? 2 : 17])
            let bottom = Color(hex: t[10])
            return LinearGradient(colors: [top, mid, bottom], startPoint: .top, endPoint: .bottom)
        }
        let sky = Palette.skies[scene.region.skyIndex]
        let vines = Palette.vines[scene.vines.rawValue]
        return LinearGradient(
            colors: [Color(hex: sky[0]), Color(hex: sky[2]), Color(hex: vines[2])],
            startPoint: .top, endPoint: .bottom
        )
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

/// CoreGraphics colour value built directly from hex without SwiftUI bridging.
struct PaintColor: Sendable {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat
    let a: CGFloat

    init(_ hex: UInt32, alpha: Int = 255) {
        r = CGFloat((hex >> 16) & 0xFF) / 255
        g = CGFloat((hex >> 8) & 0xFF) / 255
        b = CGFloat(hex & 0xFF) / 255
        a = CGFloat(alpha) / 255
    }

    var cgColor: CGColor {
        CGColor(colorSpace: Canvas2D.colorSpace, components: [r, g, b, a])!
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
    private var p: [PaintColor] {
        let sky = Palette.skies[scene.region.skyIndex]
        let vines = Palette.vines[scene.vines.rawValue]
        return (Array(sky[0..<3]) + [0xFFF2AD] + Array(sky[3..<6]) + vines + [0xFFF0C8]).map { PaintColor($0) }
    }

    private var ink: PaintColor { PaintColor(Palette.skies[scene.region.skyIndex][6]) }
    private var inkHex: UInt32 { Palette.skies[scene.region.skyIndex][6] }
    private var light: PaintColor { PaintColor(0xFFF1CF) }
    private var water: PaintColor { PaintColor(Palette.water[scene.region.skyIndex]) }

    // Scene geometry: the horizon, the landmark's place, the sun.
    private var h: CGFloat { detail ? 213 : 182 }
    private var skyLine: CGFloat { detail ? 213 : 182 }
    private var tx: CGFloat { detail ? 78 : 184 }
    private var sun: CGPoint { detail ? CGPoint(x: 298, y: 146) : CGPoint(x: 268, y: 33) }
    private var sunRadius: CGFloat { detail ? 35 : 21 }

    func paint(in ctx: CGContext, size: CGSize) {
        let W = self.W, H = self.H, h = self.h, skyLine = self.skyLine, detail = self.detail, sun = self.sun, inkHex = self.inkHex
        let scaleX = size.width / W, scaleY = size.height / H
        ctx.scaleBy(x: scaleX, y: scaleY)
        let r = scene.region.rawValue
        var random = SeededRandom(seed: UInt32(1046 + 300 * r))
        let c = Canvas2D(ctx: ctx, width: W, height: H)
        let p = self.p

        // The sky, the sun's glow, the haze and a few clouds.
        c.verticalRect(0, 0, W, H, y1: 0, y2: h + 28, stops: [(0, p[0]), (0.47, p[1]), (1, p[2])])
        c.radialRect(0, 0, W, H, center: sun, endRadius: 104, stops: [
            (0, PaintColor(0xFFF7BF, alpha: 0xC4)),
            (1, PaintColor(0xFFECAF, alpha: 0)),
        ])
        let hazeColor = PaintColor(0xFFF7EC, alpha: 0x6A)
        for _ in 0..<48 {
            let x = random.next() * W, y = skyLine - 80 + random.next() * 65
            let a = random.next() * 35, b = random.next() * 0.95
            c.oval(x, y, a, b, hazeColor, rotation: -0.027)
        }
        c.cloud(43, skyLine - 56, detail ? 0.78 : 0.48)
        c.cloud(357, skyLine - 30, 0.52)
        c.cloud(110, skyLine - 48, 0.4)
        c.oval(sun.x, sun.y, sunRadius, sunRadius * scaleX / scaleY, p[3])
        // A few birds.
        let birdColor = PaintColor(inkHex, alpha: 0x88)
        for i in 0..<4 {
            let fi = CGFloat(i)
            let x = detail ? 109 + fi * 10 : 232 + fi * 6
            let y = (detail ? skyLine - 86 : skyLine - 40) + sin(fi * 1.6) * 6
            let s = random.next() * 2 + 1
            c.line([(x - s, y - 1), (x - 0.4, y - 0.5), (x, y + 0.6), (x + s * 0.4, y - 0.6), (x + s * 1.3, y - 1.6)],
                   birdColor, 0.8)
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
            field = landmark(scene.region, c, &random, field: field)
        }

        // The vines: far rows in the light, near rows in the wine's colours.
        let clamp: (CGFloat) -> CGFloat = { x in min(field(x), H - 21) }
        let far = PaintColor(Palette.vines[scene.vines.rawValue][4], alpha: 0xBC)
        c.vineyard(&random, clamp, focus: detail ? 235 : 161, p[7], light: far, slope: -52 + rf * 8)
        let base: (CGFloat) -> CGFloat = { x in max(near(x), clamp(x) + 12) }
        c.vineyard(&random, base, focus: detail ? 85 : 55, p[9], light: p[8], slope: r % 2 == 1 ? 109 : 154)
        if scene.region == .burgundy || scene.region == .champagne {
            let wall = stride(from: CGFloat(0), to: W, by: 2).map { ($0, base($0) + 1) }
            c.line(wall, PaintColor(scene.region == .burgundy ? 0xE49556 : 0xFBEEC6), 3)
            c.line(wall, p[9], 0.6)
        }
        for _ in 0..<24 {
            let x = random.next() * W, y = base(x) + 4
            if x < 28 || x > W - 45 { c.tree(&random, x, y, random.next() * 42 + 10, p[9]) }
        }

        // The hedge in front, batched into a single path for speed.
        let hedgePath = CGMutablePath()
        var x: CGFloat = 0
        while x < W {
            let y = H - (detail ? 20 : 9) - pow((x - W * 0.46) / (W * 0.54), 2) * 28
            let oy = y + random.next() * 9
            let ob = random.next() * 8
            hedgePath.addEllipse(in: CGRect(x: x - 4, y: oy - ob, width: 8, height: 2 * ob))
            hedgePath.addRect(CGRect(x: x, y: y + 6, width: 2, height: H - y))
            x += 1.1
        }
        c.fill(hedgePath, p[10])

        let hedge = Palette.vines[scene.vines.rawValue][3]
        c.verticalRect(0, H - 74, W, 74, y1: H - 74, y2: H, stops: [
            (0, PaintColor(hedge, alpha: 0)),
            (1, PaintColor(hedge, alpha: detail ? 0x80 : 0xEF)),
        ])
    }

    /// The scene's landmark, between the far hills and the vines; returns the ground the
    /// far rows of vines start from.
    private func landmark(
        _ region: VineyardLandscape.Scene.Region, _ c: Canvas2D, _ random: inout SeededRandom,
        field: @escaping (CGFloat) -> CGFloat
    ) -> (CGFloat) -> CGFloat {
        let h = self.h, tx = self.tx, H = self.H, W = self.W, p = self.p
        let ink = self.ink, light = self.light, detail = self.detail, water = self.water, sun = self.sun, inkHex = self.inkHex
        switch region {
        case .bordeaux:
            c.waterline(&random, y: h + 30, depth: 52, top: PaintColor(0xFFC399), water: water, sunX: sun.x)
            let bank: (CGFloat) -> CGFloat = { x in h + 51 + 21 * sin((x - tx) / 99 - 1.6) + cos(x / 34) * 2 }
            c.band(&random, bank, PaintColor(0x822656), depth: 4)
            c.estate(&random, tx, bank(tx) - 1, detail ? 1.12 : 0.9, ink: ink, lit: p[12], ground: p[6])
            for i in 0..<5 {
                let x = tx + 61 + CGFloat(i) * 7
                c.tree(&random, x, bank(x), 16 + random.next() * 19, ink)
            }
            c.sail(detail ? 305 : 88, h + 41, 0.75, ink: ink)
            return { x in h + 67 + 12 * sin(x / 75 + 3) }
        case .burgundy:
            let bump: (CGFloat) -> CGFloat = { x in h + 32 - sin(x / 67) * 17 + cos(x / 44) * 8 }
            c.band(&random, bump, PaintColor(0x627E5D))
            c.vineyard(&random, { bump($0) + 3 }, focus: 310, PaintColor(0x759B57), light: PaintColor(0xF4BE56), slope: -40)
            let bank: (CGFloat) -> CGFloat = { x in h + 54 + 14 * sin((x - tx) / 62 - 1.6) }
            c.band(&random, bank, PaintColor(0x406545), depth: 6)
            c.village(&random, tx, bank(tx) - 7, detail ? 1.1 : 0.87, roof: PaintColor(0xA34430), ground: p[6], ink: ink, light: light)
            return { x in h + 77 + 13 * sin((x - 64) / 68) }
        case .champagne:
            let crest: (CGFloat) -> CGFloat = { x in h + 30 + 12 * sin((x - tx) / 84 - 2) }
            c.band(&random, crest, PaintColor(0x4E8C79))
            c.vineyard(&random, crest, focus: tx + 90, PaintColor(0x70AC72), light: PaintColor(0xF5E599), slope: 10)
            let f: (CGFloat) -> CGFloat = { x in h + 63 - 19 * cos((x - tx) / 71) }
            c.band(&random, f, PaintColor(0x2A645D), depth: 7)
            for i in 0..<8 {
                let x = tx + CGFloat(i) * 9 - 47
                c.tree(&random, x, f(x) + 4, 14 + random.next() * 19, ink)
            }
            c.withTransform(translateX: tx, translateY: f(tx), scale: 0.86) {
                c.house(0, 0, 45, 19, roof: ink, ink: ink, light: light)
                c.rect(-9, -32, 18, 30, light)
                c.rect(-10, -36, 20, 5, ink)
                for i: CGFloat in [-8, 7] {
                    c.rect(i - 3, -43, 7, 27, light)
                    c.rect(i - 3, -44, 7, 4, ink)
                    c.rect(i - 0.5, -38, 1.8, 8, ink)
                    c.rect(i, -47, 1, 5, ink)
                }
                c.oval(1, -23, 3, 3, ink)
                c.rect(-1, -16, 4, 10, ink)
            }
            return { x in h + 70 + 12 * cos(x / 46) }
        case .provence:
            let y = h + (detail ? 5 : 23)
            c.waterline(&random, y: y, depth: H - y, top: PaintColor(0x8DE1E0), water: water, sunX: sun.x)
            for i in 0..<2 {
                let dx = CGFloat(i) * 36
                c.polygon([
                    (0, y - (detail ? 54 : 25) + dx), (39, y - 31 + dx * 0.6), (88, y - 24 + dx * 0.5),
                    (105, y - 10 + dx * 0.5), (175 - dx, y + 3 + dx * 0.5), (0, y + 3 + dx * 0.5),
                ], p[5 + i])
            }
            c.polygon([(W, y - 30), (W - 42, y - 22), (W - 52, y - 8), (W - 89, y - 4), (W - 110, y + 6), (W, y + 6)], PaintColor(0x5358A2))
            c.sail(279, y + 36, 1.22, ink: ink)
            c.sail(245, y + 25, 0.65, ink: ink)
            c.sail(130, y + 23, 0.62, ink: ink)
            let f: (CGFloat) -> CGFloat = { x in h + 62 - 24 * cos((x - tx) / 55) + 7 * cos(x / 19) }
            c.band(&random, f, PaintColor(0x277467), depth: 6)
            c.village(&random, tx, f(tx) - 2, 0.73, roof: PaintColor(0xC84C2A), ground: p[6], ink: ink, light: light, spire: false)
            let pineX: CGFloat = detail ? 34 : 60
            c.pine(&random, pineX, f(pineX) + 14, detail ? 1.22 : 0.82, umbrella: true, ink: ink)
            c.pine(&random, 379, f(379) + 28, 1.43, umbrella: true, ink: ink)
            return { x in h + 89 + 12 * sin(x / 51) }
        case .rhone:
            let riverX: CGFloat = detail ? 277 : 246
            for i in 0..<2 {
                let fi = CGFloat(i)
                let f: (CGFloat) -> CGFloat = { x in
                    h + (detail ? 9 : 27) + 28 * fi - 38 * cos((x - 12) / 81 + fi * 0.34) + cos(x / 24) * 6
                }
                c.band(&random, f, PaintColor(i == 1 ? 0x91325B : 0xC6606A))
                for j in 0..<6 {
                    let terrace = stride(from: CGFloat(0), to: W, by: 3).map { ($0, f($0) + 6 + CGFloat(j) * 5) }
                    c.line(terrace, PaintColor(0xFFB476, alpha: 0xB3), 1.8)
                }
            }
            let yy = h + (detail ? 38 : 29)
            let river = CGMutablePath()
            river.move(to: CGPoint(x: riverX - 32, y: yy))
            river.addCurve(to: CGPoint(x: riverX - 89, y: yy + 87), control1: CGPoint(x: riverX + 130, y: yy + 7), control2: CGPoint(x: riverX - 112, y: yy + 32))
            river.addLine(to: CGPoint(x: riverX + 53, y: yy + 87))
            river.addCurve(to: CGPoint(x: riverX - 32, y: yy), control1: CGPoint(x: riverX - 72, y: yy + 53), control2: CGPoint(x: riverX + 151, y: yy + 3))
            c.fill(river, PaintColor(0x73D7EB))
            let crest: (CGFloat) -> CGFloat = { x in
                h + 60 - 37 * cos((x - tx) / 62) + (detail ? 0 : 21 * sin((x - 173) / 52))
            }
            c.band(&random, crest, PaintColor(0x632042))
            let top = crest(tx)
            c.rect(tx - 7, top - 27, 16, 30, PaintColor(0xF3A268))
            c.rect(tx + 3, top - 27, 7, 30, PaintColor(0xBA5342))
            for i in stride(from: CGFloat(-7), to: 8, by: 5) { c.rect(tx + i, top - 30, 3, 4, PaintColor(0xFFCC7C)) }
            c.rect(tx - 3, top - 21, 3, 5, ink)
            c.tree(&random, tx + 18, top + 3, 37, ink)
            return { x in crest(x) + 15 }
        case .loire:
            let y = h + 38
            c.waterline(&random, y: y, depth: H - y, top: PaintColor(0xBCF4E3), water: water, sunX: sun.x)
            c.estate(&random, tx, y - 6, 1.15, ink: ink, lit: p[12], ground: p[6])
            let ripples = CGMutablePath()
            for _ in 0..<60 {
                let x = tx - 36 + random.next() * 74
                let yy = y + 7 + random.next() * 6
                ripples.addRect(CGRect(x: x, y: yy, width: 1 + random.next() * 6, height: 0.45))
            }
            c.fill(ripples, PaintColor(0xE8FFFF, alpha: 0xBA))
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
            for i in 0..<2 {
                let fi = CGFloat(i)
                let f: (CGFloat) -> CGFloat = { x in
                    h + (detail ? -5 : 13) + fi * 29 - 27 * sin(x / 64 + fi * 3) - 11 * cos(x / 43)
                }
                c.band(&random, f, PaintColor(i == 1 ? 0x427677 : 0x576C9E), depth: 6)
                let pines = CGMutablePath()
                for _ in 0..<88 {
                    let x = random.next() * W
                    c.appendSmallPine(to: pines, x: x, y: f(x) + 4, s: 0.09 + random.next() * 0.21)
                }
                c.fill(pines, ink)
            }
            let f: (CGFloat) -> CGFloat = { x in h + 62 - 14 * cos((x - tx) / 69) }
            c.band(&random, f, PaintColor(0x3A6554), depth: 4)
            c.village(&random, tx, f(tx) - 5, 1.31, roof: PaintColor(0xAF3531), ground: p[6], ink: ink, light: light)
            return { x in h + 80 + 16 * sin(x / 57 + 1) }
        case .savoie:
            c.mountain(350, h - 67, 116, p[4], ink: inkHex)
            c.mountain(137, h - (detail ? 34 : 10), 93, PaintColor(0x73A4CD), ink: inkHex)
            c.mountain(61, h - (detail ? 58 : 12), 100, PaintColor(0x6692C5), ink: inkHex)
            c.mountain(233, h - (detail ? 23 : 9), 75, PaintColor(0x416BB2), ink: inkHex)
            let shore: (CGFloat) -> CGFloat = { x in h + 46 - 20 * cos(x / 74) }
            c.band(&random, shore, PaintColor(0x255480))
            c.waterline(&random, y: h + 51, depth: H - h - 51, top: PaintColor(0xA0F4E6), water: water, sunX: sun.x)
            c.sail(270, h + 67, 0.67, ink: ink)
            let f: (CGFloat) -> CGFloat = { x in h + 87 - 22 * cos((x - tx) / 63) }
            c.band(&random, f, PaintColor(0x226961))
            c.house(tx, f(tx) + 3, 31, 13, roof: PaintColor(0x6B3235), ink: ink, light: light)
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

/// Fast thread-safe CoreGraphics drawing helpers in the mockup's drawing space.
struct Canvas2D {
    static let colorSpace = CGColorSpaceCreateDeviceRGB()

    let ctx: CGContext
    let width: CGFloat
    let height: CGFloat

    func withTransform(translateX: CGFloat, translateY: CGFloat, scale: CGFloat, _ body: () -> Void) {
        ctx.saveGState()
        ctx.translateBy(x: translateX, y: translateY)
        ctx.scaleBy(x: scale, y: scale)
        body()
        ctx.restoreGState()
    }

    func withAlpha(_ alpha: CGFloat, _ body: () -> Void) {
        ctx.saveGState()
        ctx.setAlpha(alpha)
        body()
        ctx.restoreGState()
    }

    func fill(_ path: CGPath, _ color: PaintColor) {
        ctx.setFillColor(red: color.r, green: color.g, blue: color.b, alpha: color.a)
        ctx.addPath(path)
        ctx.fillPath()
    }

    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: PaintColor) {
        ctx.setFillColor(red: color.r, green: color.g, blue: color.b, alpha: color.a)
        ctx.fill(CGRect(x: x, y: y, width: w, height: h))
    }

    func verticalRect(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
        y1: CGFloat, y2: CGFloat, stops: [(CGFloat, PaintColor)]
    ) {
        linearRect(x, y, w, h, start: CGPoint(x: 0, y: y1), end: CGPoint(x: 0, y: y2), stops: stops)
    }

    func linearRect(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
        start: CGPoint, end: CGPoint, stops: [(CGFloat, PaintColor)]
    ) {
        guard let gradient = makeGradient(stops) else { return }
        ctx.saveGState()
        ctx.clip(to: CGRect(x: x, y: y, width: w, height: h))
        ctx.drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    func radialRect(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
        center: CGPoint, endRadius: CGFloat, stops: [(CGFloat, PaintColor)]
    ) {
        guard let gradient = makeGradient(stops) else { return }
        ctx.saveGState()
        ctx.clip(to: CGRect(x: x, y: y, width: w, height: h))
        ctx.drawRadialGradient(
            gradient, startCenter: center, startRadius: 0,
            endCenter: center, endRadius: endRadius,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    private func makeGradient(_ stops: [(CGFloat, PaintColor)]) -> CGGradient? {
        var components: [CGFloat] = []
        components.reserveCapacity(stops.count * 4)
        var locations: [CGFloat] = []
        locations.reserveCapacity(stops.count)
        for (loc, color) in stops {
            components.append(color.r)
            components.append(color.g)
            components.append(color.b)
            components.append(color.a)
            locations.append(loc)
        }
        return CGGradient(colorSpace: Self.colorSpace, colorComponents: components, locations: locations, count: stops.count)
    }

    func oval(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat, _ color: PaintColor, rotation: CGFloat = 0) {
        ctx.setFillColor(red: color.r, green: color.g, blue: color.b, alpha: color.a)
        if rotation == 0 {
            ctx.fillEllipse(in: CGRect(x: x - a, y: y - b, width: 2 * a, height: 2 * b))
        } else {
            ctx.saveGState()
            ctx.translateBy(x: x, y: y)
            ctx.rotate(by: rotation)
            ctx.fillEllipse(in: CGRect(x: -a, y: -b, width: 2 * a, height: 2 * b))
            ctx.restoreGState()
        }
    }

    func polygon(_ points: [(CGFloat, CGFloat)], _ color: PaintColor) {
        guard let first = points.first else { return }
        ctx.setFillColor(red: color.r, green: color.g, blue: color.b, alpha: color.a)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: first.0, y: first.1))
        for point in points.dropFirst() { ctx.addLine(to: CGPoint(x: point.0, y: point.1)) }
        ctx.closePath()
        ctx.fillPath()
    }

    func line(_ points: [(CGFloat, CGFloat)], _ color: PaintColor, _ width: CGFloat) {
        guard let first = points.first else { return }
        ctx.setStrokeColor(red: color.r, green: color.g, blue: color.b, alpha: color.a)
        ctx.setLineWidth(width)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: first.0, y: first.1))
        for point in points.dropFirst() { ctx.addLine(to: CGPoint(x: point.0, y: point.1)) }
        ctx.strokePath()
    }

    func cloud(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        guard let gradient = makeGradient([
            (0, PaintColor(0xFFFDF3, alpha: 0xB3)),
            (1, PaintColor(0xFFEDE6, alpha: 0x66)),
        ]) else { return }
        ctx.saveGState()
        ctx.translateBy(x: x, y: y)
        ctx.scaleBy(x: s, y: s)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -57, y: 0))
        ctx.addQuadCurve(to: CGPoint(x: -37, y: -5), control: CGPoint(x: -49, y: -6))
        ctx.addCurve(to: CGPoint(x: -23, y: -10), control1: CGPoint(x: -34, y: -12), control2: CGPoint(x: -29, y: -14))
        ctx.addCurve(to: CGPoint(x: 3, y: -17), control1: CGPoint(x: -14, y: -29), control2: CGPoint(x: -3, y: -23))
        ctx.addCurve(to: CGPoint(x: 21, y: -10), control1: CGPoint(x: 13, y: -18), control2: CGPoint(x: 17, y: -15))
        ctx.addCurve(to: CGPoint(x: 38, y: -5), control1: CGPoint(x: 28, y: -11), control2: CGPoint(x: 32, y: -10))
        ctx.addQuadCurve(to: CGPoint(x: 57, y: 0), control: CGPoint(x: 45, y: -6))
        ctx.closePath()
        ctx.clip()
        ctx.drawLinearGradient(
            gradient, start: CGPoint(x: 0, y: -23), end: CGPoint(x: 0, y: 1),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    func hill(_ random: inout SeededRandom, _ ground: (CGFloat) -> CGFloat, _ color: PaintColor, jitter: CGFloat = 1) {
        ctx.setFillColor(red: color.r, green: color.g, blue: color.b, alpha: color.a)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 0, y: height))
        var x: CGFloat = 0
        while x <= width {
            ctx.addLine(to: CGPoint(x: x, y: ground(x) + random.next() * jitter))
            x += 1
        }
        ctx.addLine(to: CGPoint(x: width, y: height))
        ctx.closePath()
        ctx.fillPath()
    }

    func shrubs(_ random: inout SeededRandom, _ ground: (CGFloat) -> CGFloat, _ color: PaintColor, depth: CGFloat = 3) {
        let path = CGMutablePath()
        for _ in 0..<256 {
            let x = random.next() * width
            let a = random.next() * 5, b = random.next() * depth
            path.addEllipse(in: CGRect(x: x - a, y: ground(x) + 1 - b, width: 2 * a, height: 2 * b))
        }
        fill(path, color)
    }

    /// A hill with its brush along the crest.
    func band(_ random: inout SeededRandom, _ ground: (CGFloat) -> CGFloat, _ color: PaintColor, depth: CGFloat = 4) {
        hill(&random, ground, color)
        shrubs(&random, ground, color, depth: depth)
    }

    func tree(_ random: inout SeededRandom, _ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ color: PaintColor) {
        let w = h * (0.05 + random.next() * 0.048)
        rect(x - 0.45, y - h * 0.41, 0.9, h * 0.44, color)
        oval(x, y - h * 0.55, w, h * 0.48, color, rotation: (random.next() - 0.5) * 0.09)
        let foliage = CGMutablePath()
        let rx = w * 0.4, ry = w * 0.7
        for _ in 0..<Int(h.rounded(.up)) {
            let f = random.next()
            let ox = x + sin(f * 3.14) * (random.next() * 2 - 1) * w
            let oy = y - h * (0.12 + f * 0.86)
            foliage.addEllipse(in: CGRect(x: ox - rx, y: oy - ry, width: 2 * rx, height: 2 * ry))
        }
        fill(foliage, color)
    }

    /// Rows of vines fanning out from a vanishing point, widening as they come near.
    func vineyard(
        _ random: inout SeededRandom, _ ground: (CGFloat) -> CGFloat, focus: CGFloat,
        _ color: PaintColor, light: PaintColor, slope: CGFloat
    ) {
        hill(&random, ground, color)
        let path = CGMutablePath()
        var left: [CGPoint] = []
        var right: [CGPoint] = []
        left.reserveCapacity(200)
        right.reserveCapacity(200)
        for i in -60...60 {
            let x = focus + CGFloat(i) * 6, dy = ground(x), drift = (x - focus) * 1.85 + slope, depth = height - dy + 20
            if depth <= 0 { continue }
            left.removeAll(keepingCapacity: true)
            right.removeAll(keepingCapacity: true)
            var j: CGFloat = 0
            while j <= depth {
                let t = j / depth, u = x + drift * t + sin(t * 2.7) * 12
                let b = (0.46 + 4.4 * t) * (0.52 + random.next() * 0.7)
                left.append(CGPoint(x: u - b, y: j + dy))
                right.append(CGPoint(x: u + b, y: j + dy))
                j += 1.4
            }
            guard let first = left.first else { continue }
            path.move(to: first)
            for k in 1..<left.count { path.addLine(to: left[k]) }
            for k in stride(from: right.count - 1, through: 0, by: -1) { path.addLine(to: right[k]) }
            path.closeSubpath()
        }
        fill(path, light)
    }

    /// A small château: a lit façade, two towers, a pediment, dark windows.
    func estate(
        _ random: inout SeededRandom, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat,
        ink dark: PaintColor, lit: PaintColor, ground: PaintColor
    ) {
        withTransform(translateX: x, translateY: y, scale: s) {
            let wall = PaintColor(0xD87A63)
            let bushes = CGMutablePath()
            for _ in 0..<14 {
                let a = random.next() * 100 - 51
                let rx = random.next() * 11, ry = 3 + random.next() * 6
                bushes.addEllipse(in: CGRect(x: a - rx, y: 2 - ry, width: 2 * rx, height: 2 * ry))
            }
            fill(bushes, ground)
            for a: CGFloat in [-43, -38, -33, 32, 40, 44] {
                tree(&random, a, 3 + random.next() * 3, 12 + random.next() * 18, dark)
            }
            rect(-25, -14, 50, 16, lit)
            rect(-26, -13, 4, 14, wall)
            polygon([(-27, -14), (-22, -21), (20, -21), (26, -14)], dark)
            for a: CGFloat in [-22, 20] {
                rect(a - 4, -18, 9, 20, lit)
                rect(a - 4, -18, 3, 20, wall)
                polygon([(a - 6, -18), (a - 2, -27), (a + 2, -27), (a + 7, -18)], dark)
                rect(a - 1, -31, 0.8, 5, dark)
                for b: CGFloat in [-14, -8, -3] { rect(a, b, 1.8, 3, dark) }
            }
            var i = -14
            while i < 16 {
                let fi = CGFloat(i)
                rect(fi, -11, 1.3, 3, dark)
                rect(fi, -5, 1.4, 5, dark)
                if i % 8 == -6 || i % 8 == 2 { rect(fi, -23, 1.5, 4, dark) }
                i += 4
            }
            rect(-7, -15, 14, 16, lit)
            polygon([(-9, -15), (0, -21), (9, -15)], dark)
            rect(-2, -6, 4, 7, dark)
            oval(0, -6, 2, 2, dark)
            for a: CGFloat in [-5, 0, 5] { rect(a - 1, -13, 1.7, 3, dark) }
        }
    }

    /// A house: a lit wall, its shaded side, a roof and a row of windows.
    func house(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat, _ b: CGFloat, roof: PaintColor, ink: PaintColor, light: PaintColor) {
        rect(x - d / 2, y - b, d, b, light)
        rect(x - d / 2, y - b, d * 0.31, b, PaintColor(0xD58A70))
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
        roof: PaintColor, ground: PaintColor, ink: PaintColor, light: PaintColor, spire: Bool = true
    ) {
        withTransform(translateX: x, translateY: y, scale: s) {
            let gardens = CGMutablePath()
            for _ in 0..<25 {
                let u = random.next() * 90 - 45
                let ry = 5 + random.next() * 9
                gardens.addEllipse(in: CGRect(x: u - 7, y: abs(u) * 0.18 - ry, width: 14, height: 2 * ry))
            }
            fill(gardens, ground)
            for _ in 0..<18 {
                let u = random.next() * 75 - 38
                let d = 7 + random.next() * 9, b = 5 + random.next() * 8
                house(u, abs(u) * 0.27 - 3, d, b, roof: roof, ink: ink, light: light)
            }
            if spire {
                rect(-5, -28, 10, 26, light)
                rect(-5, -28, 3, 26, PaintColor(0xD48C69))
                polygon([(-7, -28), (0, -51), (7, -28)], ink)
                rect(-1, -25, 2, 6, ink)
                oval(0, -14, 2, 2, ink)
                rect(-0.5, -54, 1, 5, ink)
            }
            for i in stride(from: CGFloat(-38), through: 32, by: 10) {
                let yy = 6 + abs(i) * 0.16 + random.next() * 6
                let d = 9 + random.next() * 9, b = 8 + random.next() * 6
                let tile = random.next() < 0.4 ? PaintColor(0xEF7841) : roof
                house(i, yy, d, b, roof: tile, ink: ink, light: light)
            }
        }
    }

    func appendSmallPine(to path: CGMutablePath, x: CGFloat, y: CGFloat, s: CGFloat) {
        path.addRect(CGRect(x: x - 0.9 * s, y: y - 44 * s, width: 1.8 * s, height: 44 * s))
        for i in 0..<9 {
            let fi = CGFloat(i), u = (3 + fi * 0.82) * s
            path.move(to: CGPoint(x: x - u, y: y - (35 - fi * 3.95) * s))
            path.addLine(to: CGPoint(x: x, y: y - (50 - fi * 3.95) * s))
            path.addLine(to: CGPoint(x: x + u, y: y - (35 - fi * 3.95) * s))
            path.closeSubpath()
        }
    }

    /// A pine: tall and narrow, or the wide umbrella of the Mediterranean.
    func pine(_ random: inout SeededRandom, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, umbrella: Bool = false, ink: PaintColor) {
        if umbrella {
            line([(x, y), (x - 3 * s, y - 27 * s), (x + 3 * s, y - 60 * s)], ink, 3 * s)
            let canopy = CGMutablePath()
            for _ in 0..<10 {
                let a = random.next() * 43 - 23
                line([(x - 3 * s, y - 29 * s), (x + a * s, y - (55 - abs(a) * 0.3) * s)], ink, 1.35 * s)
                let rx = (11 + random.next() * 7) * s, ry = (6 + random.next() * 4) * s
                let cx = x + a * s, cy = y - (63 - abs(a) * 0.42) * s
                canopy.addEllipse(in: CGRect(x: cx - rx, y: cy - ry, width: 2 * rx, height: 2 * ry))
            }
            fill(canopy, ink)
        } else {
            let path = CGMutablePath()
            appendSmallPine(to: path, x: x, y: y, s: s)
            fill(path, ink)
        }
    }

    /// Water from a line down, glittering, brighter under the sun.
    func waterline(
        _ random: inout SeededRandom, y: CGFloat, depth: CGFloat, top: PaintColor, water: PaintColor, sunX: CGFloat,
        deep: PaintColor = PaintColor(0x287D9F)
    ) {
        verticalRect(0, y, width, depth, y1: y, y2: y + depth, stops: [(0, top), (0.36, water), (1, deep)])
        let glints = CGMutablePath()
        for _ in 0..<210 {
            let x = random.next() * width, yy = y + random.next() * depth
            glints.addRect(CGRect(x: x, y: yy, width: 1 + random.next() * 14, height: 0.35 + random.next() * 0.48))
        }
        fill(glints, PaintColor(0xFFFED6, alpha: 0x91))
        let sparkle = CGMutablePath()
        for _ in 0..<70 {
            let x = sunX + random.next() * 66 - 36, yy = y + random.next() * depth
            sparkle.addRect(CGRect(x: x, y: yy, width: random.next() * 12, height: 0.55))
        }
        fill(sparkle, PaintColor(0xFFF6B8, alpha: 0xBF))
    }

    func sail(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, ink: PaintColor) {
        polygon([(x, y), (x, y - 14 * s), (x - 7 * s, y)], PaintColor(0xFFFBE9))
        polygon([(x + s, y), (x + s, y - 10 * s), (x + 6 * s, y)], PaintColor(0xFFEAAA))
        line([(x - 8 * s, y + 1), (x + 7 * s, y + 1)], ink, 1)
    }

    /// A peak, its shaded flank and its snow.
    func mountain(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ color: PaintColor, ink: UInt32) {
        let pts: [(CGFloat, CGFloat)] = [
            (x - z * 1.7, y + z), (x - z * 0.83, y + z * 0.55), (x - z * 0.59, y + z * 0.33),
            (x - z * 0.5, y + z * 0.35), (x - z * 0.25, y + z * 0.12), (x - z * 0.18, y + z * 0.15),
            (x, y), (x + z * 0.23, y + z * 0.25), (x + z * 0.33, y + z * 0.21), (x + z * 0.6, y + z * 0.45),
            (x + z * 1.44, y + z), (x + z * 1.44, height), (x - z * 1.7, height),
        ]
        polygon(pts, color)
        polygon([pts[6], pts[7], pts[8], pts[9], pts[10], (x + z * 0.13, y + z * 0.58), (x + z * 0.06, y + z * 0.45), (x - z * 0.15, y + z * 0.5)],
                PaintColor(ink, alpha: 0x55))
        let snow: [(CGFloat, CGFloat)] = Array(pts[2..<10]) + [
            (x + z * 0.34, y + z * 0.32), (x + z * 0.38, y + z * 0.43), (x + z * 0.21, y + z * 0.31),
            (x + z * 0.1, y + z * 0.32), (x, y + z * 0.13), (x - z * 0.03, y + z * 0.31),
            (x - z * 0.16, y + z * 0.38), (x - z * 0.14, y + z * 0.24), (x - z * 0.4, y + z * 0.47),
            (x - z * 0.38, y + z * 0.37),
        ]
        polygon(snow, PaintColor(0xFFF9EF))
    }
}

/// The mockup's linear congruential generator, so the painting matches it stroke for
/// stroke and never changes from one launch to the next.
struct SeededRandom: Sendable {
    var seed: UInt32

    @inline(__always)
    mutating func nextRaw() -> UInt32 {
        seed = seed &* 1_664_525 &+ 1_013_904_223
        return seed
    }

    @inline(__always)
    mutating func next() -> CGFloat {
        CGFloat(nextRaw()) / 4_294_967_296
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
