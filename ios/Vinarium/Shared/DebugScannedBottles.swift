#if DEBUG
import SwiftUI

/// Visual references for full-bottle scans. Each fixture goes through
/// the production style resolver and bitmap cache. No account or camera needed.
struct DebugScannedBottles: View {
    enum Gallery { case samples, detailed, beers, spirits, others, longNames, unseenBottles }
    var gallery = Gallery.samples

    private struct Sample {
        let name: String
        var type: BeverageType = .wine
        var subtype: BeverageSubtype?
        var color: WineColor?
        var family: BottleArtwork.LabelFamily?
        var vineyard: String?
        var classification: String?
        var year: Int?
        let traits: BottleArtwork.LabelTraits?
    }

    private static let samples: [Sample] = [
        Sample(name: "Château Varenne", color: .red, family: .chateau, vineyard: "Saint-Émilion", year: 2019, traits: .init(
            paper: 0x102038, ink: 0xFFF3D4, metallic: true, typeface: .didone, capitals: true, frame: true, emblem: .castle,
            bottleShape: .bordeaux, glassColor: 0x161914, closure: .capsule, closureColor: 0xC07650)),
        Sample(name: "Les Ormes", color: .white, family: .burgundy, vineyard: "Meursault", year: 2022, traits: .init(
            paper: 0xF9EFDD, ink: 0x781C25, typeface: .garalde, frame: true,
            bottleShape: .burgundy, glassColor: 0x54551B, closure: .wax, closureColor: 0xA7191C)),
        Sample(name: "Steinberg", color: .white, family: .alsace, vineyard: "Riesling", year: 2021, traits: .init(
            paper: 0x143E34, ink: 0xF9EDCE, metallic: true, typeface: .garalde, capitals: true, frame: true,
            emblem: .mountains, shape: .oval, bottleShape: .flute, glassColor: 0x522008,
            closure: .capsule, closureColor: 0xFFF3D8)),
        Sample(name: "Aube", color: .rosé, family: .provence, vineyard: "Côtes de Provence", year: 2024, traits: .init(
            paper: 0xFFFAF3, ink: 0x963F36, accent: 0xC3744F, typeface: .didone, capitals: true, emblem: .sun,
            bottleShape: .bordeaux, glassColor: 0xFFFFFF, liquidColor: 0xFFB88A, closure: .capsule, closureColor: 0xFAEED8)),
        Sample(name: "Derval", subtype: .sparkling, color: .white, family: .champagne, vineyard: "Champagne", traits: .init(
            paper: 0xFFF2D6, ink: 0x20180F, metallic: true, typeface: .garalde, capitals: true, frame: true, emblem: .crest,
            shape: .shield, bottleShape: .champagne, glassColor: 0x181A13, closure: .foil, closureColor: 0x24211F)),
        Sample(name: "Cairn", type: .spirit, subtype: .whisky, traits: .init(
            paper: 0x0E3337, ink: 0xFFF2D1, accent: 0xB5351B, metallic: true, typeface: .garalde,
            capitals: true, frame: true, band: true, emblem: .mountains, bottleShape: .square, glassColor: 0xFFFFFF,
            liquidColor: 0xCB5A07, closure: .wood, closureColor: 0x93532D, thickBase: true)),
        Sample(name: "Sauge", type: .spirit, subtype: .gin, traits: .init(
            paper: 0xF2EBDA, ink: 0x123E33, typeface: .didone, capitals: true, frame: true, emblem: .illustration,
            shape: .irregular, bottleShape: .round, glassColor: 0x006484, closure: .wood, closureColor: 0xD5A76A,
            ribbed: true, thickBase: true)),
        Sample(name: "Sillage", type: .beer, subtype: .ipa, traits: .init(
            paper: 0xFF553B, ink: 0x181F32, accent: 0xFFD54A, typeface: .geometricSans, capitals: true, emblem: .sun,
            shape: .square, bottleShape: .stubby, glassColor: 0x502008, closure: .crown, closureColor: 0xFD4C21)),
        Sample(name: "Abbaye du Lys", type: .beer, subtype: .triple, traits: .init(
            paper: 0xF7EAC9, ink: 0x352119, accent: 0x941813, typeface: .garalde, frame: true, band: true, emblem: .crest,
            shape: .shield, bottleShape: .champagne, glassColor: 0x461C02, closure: .cage, neckBandColor: 0x861315)),
    ]

    /// The bottles nobody photographed, one per shipped template.
    private static func templates(_ types: [BeverageType], long: Bool) -> [Sample] {
        types.flatMap { type -> [Sample] in
            let subtypes: [BeverageSubtype?] = [.beer, .spirit].contains(type) ? BeverageSubtype.allowed(for: type) : [nil]
            return subtypes.map { subtype in
                let kind = subtype.map { $0 == .other ? "\(type.rawValue) other" : $0.rawValue } ?? type.rawValue
                return Sample(name: long ? "Vieille Réserve du Domaine \(kind)" : kind.capitalized, type: type, subtype: subtype, traits: nil)
            }
        }
    }

    /// The same drinks scanned, their label read but not their bottle.
    private static let unseenBottles: [Sample] = templates([.beer, .spirit, .cider, .sake, .other], long: false).map { sample in
        Sample(name: sample.name, type: sample.type, subtype: sample.subtype, traits: .init(
            paper: 0xF7EAC9, ink: 0x352119, accent: 0x941813, typeface: .garalde, frame: true, emblem: .crest
        ))
    }

    // Each pair exercises a different combination of visible evidence and
    // defaults. The wine subtype alone supplies the Clavelin silhouette.
    private static let detailedSamples: [Sample] = [
        Sample(name: "Château La Tour Blanche", subtype: .sweet, color: .white, family: .sweet, vineyard: "Sauternes",
               classification: "1er Cru Classé en 1855", year: 2022, traits: .init(
            paper: 0xFBFBF8, ink: 0x1A1A1A, accent: 0xD4AF37, typeface: .garalde, capitals: true, band: true,
            emblem: .castle, bottleShape: .bordeaux, glassColor: 0xFFFFFF, liquidColor: 0xEAB32A, closure: .capsule,
            closureColor: 0xEFE6CF, labelTop: 33, labelHeight: 43, labelWidth: 96, cut: .crenellated,
            bandColor: 0x1C2340, bandPlace: .bottom, titleSlant: 14, titleMetallic: true)),
        Sample(name: "Château-Chalon", subtype: .vinJaune, color: .white, vineyard: "Jura", traits: .init(
            paper: 0xF5E9CC, ink: 0x845221, typeface: .garalde, capitals: true, emblem: .castle, shape: .irregular,
            glassColor: 0x43260C, closureColor: 0xF4E8C9, capsuleHeight: 23, labelTop: 57, labelHeight: 35,
            labelWidth: 93, embossed: true)),
        Sample(name: "Miraval", color: .rosé, family: .provence, vineyard: "Provence", traits: .init(
            paper: 0x261B19, ink: 0xFFF9E5, accent: 0xDDAD6C, typeface: .garalde, capitals: true,
            frame: true, emblem: .illustration, shape: .oval, bottleShape: .taperedRose, glassColor: 0xFFFFFF,
            liquidColor: 0xFFD8BC, closure: .capsule, closureColor: 0xC19B54, bodyWidth: 39, neckWidth: 10,
            shoulderStart: 34, shoulderEnd: 62, capsuleHeight: 25, labelTop: 65, labelHeight: 17, labelWidth: 43)),
        Sample(name: "Rémy Martin XO", type: .spirit, subtype: .cognac, traits: .init(
            paper: 0xE2C799, ink: 0x39211B, accent: 0xAA121A, typeface: .garalde, capitals: true,
            frame: true, emblem: .crest, shape: .oval, bottleShape: .decanter, liquidColor: 0xAB3D04,
            closure: .stopper, labelTop: 51, labelHeight: 29, labelWidth: 38)),
        Sample(name: "Woodford Reserve", type: .spirit, subtype: .whisky, traits: .init(
            paper: 0xF5DDBC, ink: 0xFFF9DD, accent: 0x67321B, typeface: .garalde, capitals: true,
            band: true, shape: .landscape, bottleShape: .bourbon, liquidColor: 0xB44304,
            closure: .wood, closureColor: 0x593322, neckBandColor: 0x593322, labelTop: 50, labelHeight: 36,
            labelWidth: 95, directPrint: true)),
        Sample(name: "Grolsch", type: .beer, subtype: .pils, traits: .init(
            paper: 0xFEFEFA, ink: 0x005736, accent: 0xBC1621, typeface: .script, emblem: .crest, shape: .oval,
            bottleShape: .swingTop, glassColor: 0x557A09, closure: .swing, labelTop: 24, labelHeight: 16,
            labelWidth: 100, embossed: true, neckLabel: true)),
        Sample(name: "Duvel", type: .beer, subtype: .blonde, traits: .init(
            paper: 0xFAFAFA, ink: 0xBA041B, accent: 0xB98D54, typeface: .blackletter,
            emblem: .crest, shape: .square, bottleShape: .belgian, glassColor: 0x722A04,
            closureColor: 0xD4B779, labelTop: 53, labelHeight: 37, labelWidth: 99)),
    ]

    private var samples: [Sample] {
        switch gallery {
        case .samples: Self.samples
        case .detailed: Self.detailedSamples
        case .beers: Self.templates([.beer], long: false)
        case .spirits: Self.templates([.spirit], long: false)
        case .others: Self.templates([.cider, .sake, .other], long: false)
        case .longNames: Self.templates([.beer, .spirit, .cider, .sake, .other], long: true)
        case .unseenBottles: Self.unseenBottles
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let samples = samples
            let count = switch gallery { case .detailed: 2; case .longNames, .unseenBottles: 5; default: 3 }
            let rows = CGFloat((samples.count + count - 1) / count)
            let height = min(gallery == .detailed ? 237 : 224, (proxy.size.height - 32 * rows) / rows, proxy.size.width / CGFloat(count) * 1.7)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: count), spacing: 16) {
                ForEach(samples, id: \.name) { sample in
                    let style = BottleArtwork.Style.of(
                        id: sample.name, beverageType: sample.type, subtype: sample.subtype, color: sample.color,
                        family: sample.family, traits: sample.traits, vintage: sample.year
                    )
                    VStack(spacing: 4) {
                        BottleArtwork(style: style, producer: nil, name: sample.name, vintage: sample.year,
                                      appellation: sample.vineyard, classification: sample.classification, height: height)
                        Text(verbatim: sample.name).font(.caption.weight(.medium)).lineLimit(1)
                            .accessibilityValue(Text(verbatim: style.scan.map { $0.silhouette.rawValue + "/" + $0.closure.rawValue } ?? "catalogue"))
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }
}
#endif
