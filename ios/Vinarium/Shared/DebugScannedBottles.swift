#if DEBUG
import SwiftUI

/// The nine visual references for full-bottle scans. Each fixture goes through
/// the production style resolver and bitmap cache. No account or camera needed.
struct DebugScannedBottles: View {
    private struct Sample {
        let name: String
        var type: BeverageType = .wine
        var subtype: BeverageSubtype?
        var color: WineColor?
        var family: BottleArtwork.LabelFamily?
        var vineyard: String?
        var year: Int?
        let traits: BottleArtwork.LabelTraits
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

    var body: some View {
        GeometryReader { proxy in
            let height = min(224, (proxy.size.height - 96) / 3)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 16) {
                ForEach(Self.samples, id: \.name) { sample in
                    let style = BottleArtwork.Style.of(
                        id: sample.name, beverageType: sample.type, subtype: sample.subtype, color: sample.color,
                        family: sample.family, traits: sample.traits, vintage: sample.year
                    )
                    VStack(spacing: 4) {
                        BottleArtwork(style: style, producer: nil, name: sample.name, vintage: sample.year,
                                      appellation: sample.vineyard, height: height)
                        Text(verbatim: sample.name).font(.caption.weight(.medium))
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
