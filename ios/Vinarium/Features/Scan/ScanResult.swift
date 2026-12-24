import Foundation

struct ScanResult: Sendable {
    /// False when the image was not an identifiable label: it opens the "no result"
    /// screen rather than an empty form to fill in.
    let recognized: Bool
    let name: String
    let beverageType: BeverageType
    let domain: String?
    let vintage: Int?
    let appellation: String?
    let cuvee: String?
    let region: String?
    let country: String?
    let color: WineColor?
    let subtype: BeverageSubtype?
    let grapeVarieties: [String]
    let alcoholContent: Double?
    let classification: String?
    let drinkFrom: Int?
    let drinkUntil: Int?
    let estimatedPrice: Double?
    /// What the photographed label looks like; nil for a typed description.
    var labelTraits: BottleArtwork.LabelTraits? = nil
    /// A wine case, closed or open, rather than a bottle.
    var isCase = false
    /// The bottles the case holds; nil when nothing on it says so.
    var caseSize: Int? = nil
}

extension ScanResult {
    /// Keep the paper outline in sync with the silhouette inferred by the renderer.
    var hybridLabelTraits: BottleArtwork.LabelTraits? {
        // A case shows its wood or its cardboard, not the label of its bottles.
        guard recognized, !isCase, [.wine, .beer, .spirit].contains(beverageType),
              var traits = labelTraits, traits.directPrint != true,
              traits.unreadableLabel != true else { return nil }
        if subtype == .vinJaune, traits.bottleShape == nil { traits.bottleShape = .clavelin }
        return traits
    }

    /// The server's answer, the same shape for a photo and a description.
    init(_ s: VinariumGraphQL.ScanResultFields) {
        self.init(
            recognized: s.recognized,
            name: s.name,
            beverageType: BeverageType(graphql: s.beverageType),
            domain: s.domain,
            vintage: s.vintage,
            appellation: s.appellation,
            cuvee: s.cuvee,
            region: s.region,
            country: s.country,
            color: s.color.map { WineColor(graphql: $0) },
            subtype: s.subtype.flatMap { BeverageSubtype(graphql: $0) },
            grapeVarieties: s.grapeVarieties ?? [],
            alcoholContent: s.alcoholContent,
            classification: s.classification,
            drinkFrom: s.drinkFrom,
            drinkUntil: s.drinkUntil,
            estimatedPrice: s.estimatedPrice,
            labelTraits: BottleArtwork.LabelTraits(s.labelTraits?.fragments.labelTraitsFields),
            isCase: s.isCase,
            caseSize: s.caseSize.map { Int($0) }
        )
    }
}

/// Web-enriched beverage metadata fetched asynchronously after a fast photo scan.
struct BeverageEnrichment: Equatable, Sendable {
    let subtype: BeverageSubtype?
    let domain: String?
    let cuvee: String?
    let alcoholContent: Double?
    let estimatedPrice: Double?
    let drinkFrom: Int?
    let drinkUntil: Int?
    let grapeVarieties: [String]
    let region: String?
    let country: String?
    let classification: String?
    let appellation: String?

    init(_ e: VinariumGraphQL.EnrichBeverageQuery.Data.EnrichBeverage) {
        self.subtype = e.subtype.flatMap { BeverageSubtype(graphql: $0) }
        self.domain = e.domain
        self.cuvee = e.cuvee
        self.alcoholContent = e.alcoholContent
        self.estimatedPrice = e.estimatedPrice
        self.drinkFrom = e.drinkFrom
        self.drinkUntil = e.drinkUntil
        self.grapeVarieties = e.grapeVarieties ?? []
        self.region = e.region
        self.country = e.country
        self.classification = e.classification
        self.appellation = e.appellation
    }
}
