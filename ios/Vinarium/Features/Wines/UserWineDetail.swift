import Foundation

struct UserWineDetail: Codable, Identifiable, Sendable {
    let id: String
    let name: String
    let beverageType: BeverageType
    let color: WineColor?
    let subtype: BeverageSubtype?
    let domain: String?
    let vintage: Int?
    let appellation: String?
    let cuvee: String?
    let region: String?
    let country: String?
    let grapeVarieties: [String]
    let alcoholContent: Double?
    let classification: String?
    let purchasePrice: Double?
    let purchaseDate: String?
    let drinkFrom: Int?
    let drinkUntil: Int?
    let notes: String?
    let giftedBy: String?
    let createdAt: Date
    let updatedAt: Date
    var cellar: CellarInfo?
    let consumption: ConsumptionInfo?
    let gift: GiftInfo?
    let recommendation: RecommendationInfo?
    let latitude: Double?
    let longitude: Double?
    let placeName: String?
    /// Whether this wine belongs to the viewer. False for a housemate's wine seen
    /// through the shared cellar — owner-only actions are hidden then.
    let isMine: Bool
    /// The owning household member's name, when the wine isn't the viewer's own.
    let ownerName: String?
    /// The files hung on the sheet, oldest first. Readable on a housemate's
    /// bottle, editable only on one's own.
    var attachments: [BeverageAttachment]
    /// The house style its bottle is drawn in, the one the home screen draws it with.
    /// Nil when the server did not say: the app then guesses it from type and colour.
    var labelFamily: BottleArtwork.LabelFamily?
    /// What the real label looks like, when a scan read it: the drawn bottle wears
    /// the closest look.
    var labelTraits: BottleArtwork.LabelTraits?
    /// The bottle's moves in the cellar, as the journal recorded them, most recent
    /// first: what the sheet's timeline is drawn from.
    var moves: [CellarMove] = []
    /// What each person thinks of the bottle, oldest first: the owner's comment
    /// and every housemate's who sees it, with their stars and heart.
    var opinions: [WineOpinion] = []
    /// Every bottle of the same wine in the household's cellars, this one included.
    var cuveeSlots: [CuveeSlot] = []
    /// The price at entry against the market's; nil while there is nothing to compare.
    var priceTrend: PriceTrend?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        beverageType = try container.decodeIfPresent(BeverageType.self, forKey: .beverageType) ?? .wine
        color = try container.decodeIfPresent(WineColor.self, forKey: .color)
        subtype = try container.decodeIfPresent(BeverageSubtype.self, forKey: .subtype)
        domain = try container.decodeIfPresent(String.self, forKey: .domain)
        vintage = try container.decodeIfPresent(Int.self, forKey: .vintage)
        appellation = try container.decodeIfPresent(String.self, forKey: .appellation)
        cuvee = try container.decodeIfPresent(String.self, forKey: .cuvee)
        region = try container.decodeIfPresent(String.self, forKey: .region)
        country = try container.decodeIfPresent(String.self, forKey: .country)
        grapeVarieties = try container.decode([String].self, forKey: .grapeVarieties)
        alcoholContent = try container.decodeIfPresent(Double.self, forKey: .alcoholContent)
        classification = try container.decodeIfPresent(String.self, forKey: .classification)
        purchasePrice = try container.decodeIfPresent(Double.self, forKey: .purchasePrice)
        purchaseDate = try container.decodeIfPresent(String.self, forKey: .purchaseDate)
        drinkFrom = try container.decodeIfPresent(Int.self, forKey: .drinkFrom)
        drinkUntil = try container.decodeIfPresent(Int.self, forKey: .drinkUntil)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        giftedBy = try container.decodeIfPresent(String.self, forKey: .giftedBy)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        cellar = try container.decodeIfPresent(CellarInfo.self, forKey: .cellar)
        consumption = try container.decodeIfPresent(ConsumptionInfo.self, forKey: .consumption)
        gift = try container.decodeIfPresent(GiftInfo.self, forKey: .gift)
        recommendation = try container.decodeIfPresent(RecommendationInfo.self, forKey: .recommendation)
        latitude = try container.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try container.decodeIfPresent(Double.self, forKey: .longitude)
        placeName = try container.decodeIfPresent(String.self, forKey: .placeName)
        isMine = try container.decodeIfPresent(Bool.self, forKey: .isMine) ?? true
        ownerName = try container.decodeIfPresent(String.self, forKey: .ownerName)
        attachments = try container.decodeIfPresent([BeverageAttachment].self, forKey: .attachments) ?? []
        labelFamily = try container.decodeIfPresent(BottleArtwork.LabelFamily.self, forKey: .labelFamily)
        labelTraits = try container.decodeIfPresent(BottleArtwork.LabelTraits.self, forKey: .labelTraits)
        moves = try container.decodeIfPresent([CellarMove].self, forKey: .moves) ?? []
        opinions = try container.decodeIfPresent([WineOpinion].self, forKey: .opinions) ?? []
        cuveeSlots = try container.decodeIfPresent([CuveeSlot].self, forKey: .cuveeSlots) ?? []
        priceTrend = try container.decodeIfPresent(PriceTrend.self, forKey: .priceTrend)
    }

    init(
        id: String, name: String, beverageType: BeverageType = .wine, color: WineColor?,
        subtype: BeverageSubtype? = nil, domain: String?, vintage: Int?,
        appellation: String?, cuvee: String? = nil, region: String?, country: String?,
        grapeVarieties: [String],
        alcoholContent: Double?, classification: String?, purchasePrice: Double?,
        purchaseDate: String?, drinkFrom: Int?, drinkUntil: Int?, notes: String?,
        giftedBy: String?, createdAt: Date, updatedAt: Date,
        cellar: CellarInfo?, consumption: ConsumptionInfo?, gift: GiftInfo?,
        recommendation: RecommendationInfo?,
        latitude: Double? = nil, longitude: Double? = nil, placeName: String? = nil,
        isMine: Bool = true, ownerName: String? = nil,
        attachments: [BeverageAttachment] = [],
        labelFamily: BottleArtwork.LabelFamily? = nil,
        labelTraits: BottleArtwork.LabelTraits? = nil,
        moves: [CellarMove] = [],
        opinions: [WineOpinion] = [],
        cuveeSlots: [CuveeSlot] = [],
        priceTrend: PriceTrend? = nil
    ) {
        self.id = id
        self.name = name
        self.beverageType = beverageType
        self.color = color
        self.subtype = subtype
        self.domain = domain
        self.vintage = vintage
        self.appellation = appellation
        self.cuvee = cuvee
        self.region = region
        self.country = country
        self.grapeVarieties = grapeVarieties
        self.alcoholContent = alcoholContent
        self.classification = classification
        self.purchasePrice = purchasePrice
        self.purchaseDate = purchaseDate
        self.drinkFrom = drinkFrom
        self.drinkUntil = drinkUntil
        self.notes = notes
        self.giftedBy = giftedBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.cellar = cellar
        self.consumption = consumption
        self.gift = gift
        self.recommendation = recommendation
        self.latitude = latitude
        self.longitude = longitude
        self.placeName = placeName
        self.isMine = isMine
        self.ownerName = ownerName
        self.attachments = attachments
        self.labelFamily = labelFamily
        self.labelTraits = labelTraits
        self.opinions = opinions
        self.moves = moves
        self.cuveeSlots = cuveeSlots
        self.priceTrend = priceTrend
    }
}

extension UserWineDetail {
    /// The price the page draws; the editor keeps the one on record.
    var shownPrice: Double? { beverageType.showsPrice ? purchasePrice : nil }

    /// Only this value belongs in the editor. Older records can hold a calendar
    /// day, while the current API supplies a timestamp with a time zone.
    var recordedPurchaseDate: Date? {
        purchaseDate.flatMap { GraphQLHelpers.parseISO8601($0) ?? GraphQLHelpers.parseISODate($0) }
    }

    /// The addition timestamp dates an existing purchase or gift. A tasting
    /// or recommendation alone does not establish how the bottle was acquired.
    var acquisition: (date: Date, giver: String?)? {
        let recorded = recordedPurchaseDate
        let giver = giftedBy?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let giver, !giver.isEmpty { return (recorded ?? createdAt, giver) }
        guard recorded != nil || purchasePrice != nil else { return nil }
        return (recorded ?? createdAt, nil)
    }
}

/// Where one bottle of the wine stands, the bottle itself or another of the same wine.
struct CuveeSlot: Codable, Equatable, Sendable {
    let beverageId: String
    let cellarId: String
    let row: Int
    let col: Int
    let rowLabel: String
    let colLabel: Int
    /// False in a cellar without slots: the row and column only order the bottles.
    var hasSlot = true
    /// What this very bottle cost, in euros. Read by the cave, not by the wine's page.
    var price: Double? = nil
}

struct CellarInfo: Codable, Sendable {
    let row: String
    let col: Int
    let dateIn: Date
    let dateOut: Date?
    /// The cellar the bottle stands in.
    var cellarId: String? = nil
    /// The slot in the cellar's grid, 0-based, to draw it on the cellar's plan.
    var rowIndex: Int? = nil
    var colIndex: Int? = nil
    /// False in a cellar without slots.
    var hasSlot = true

    enum CodingKeys: String, CodingKey {
        case row = "rowLabel"
        case col = "colLabel"
        case dateIn
        case dateOut
        case cellarId
        case rowIndex
        case colIndex
        case hasSlot
    }
}

extension CellarInfo {
    /// The place of a bottle the journal has no line for; empty without a slot, the
    /// tile above already naming the cellar.
    var recordedPlace: BottlePlace { hasSlot ? .slot("\(row)\(col)") : .cellar("") }
}

/// One line of the cellar journal for this bottle: placed in a slot or taken out of
/// it. A move between two slots is a removal and a placement on the same day.
struct CellarMove: Codable, Sendable {
    enum Kind: String, Codable, Sendable {
        case placed
        case removed
    }

    let kind: Kind
    let date: Date
    /// The slot, as the grid labels it ("A1"), or the name of a cellar without slots.
    let place: BottlePlace
    /// The housemate who moved it; nil when the viewer did.
    var byName: String?
    /// The cellar it was in, nil when it was not recorded.
    var cellar: MovementCellar? = nil
}

struct GiftInfo: Codable, Sendable {
    let giftedDate: Date
    let recipientName: String?
}

struct ConsumptionInfo: Codable, Sendable {
    let consumedDate: Date?
    let rating: Int?
    let tastingNotes: String?
    let contacts: [String]?
    let favorite: Bool?
}

/// What one person thinks of a bottle: their comment, their stars, their
/// heart. One per person; only the viewer's own is rewritten from the sheet.
struct WineOpinion: Codable, Hashable, Sendable {
    let isMine: Bool
    /// Who said it, when it is not the viewer.
    let authorName: String?
    let comment: String?
    let rating: Int?
    let favorite: Bool
    /// When they said it; nil when unknown.
    let saidAt: Date?
}

struct RecommendationInfo: Codable, Sendable {
    let recommenderName: String?
    let comment: String?
}
