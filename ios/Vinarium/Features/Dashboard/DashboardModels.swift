import Foundation

struct DashboardData: Codable, Sendable {
    let bottleCount: Int
    let capacity: Int
    let cellars: [DashboardCellar]
    let totalValue: Double
    /// Every ready bottle and every favorite, the two lists below being capped.
    let readyToDrinkCount: Int
    let favoriteCount: Int
    let readyToDrink: [DashboardWine]
    let favorites: [DashboardShelfWine]
    let recentTastings: [DashboardShelfWine]
    let lastBottle: DashboardEntry?
    let lastExit: DashboardHistoryEvent?
    let history: [DashboardHistoryEvent]
    /// Older snapshots only recorded names for households with several cellars.
    var hasMultipleCellars: Bool? = nil
    var rebuy: [RebuyWine] = []
}

struct DashboardShelfWine: Codable, Identifiable, Sendable {
    let id: String
    let name: String
    let beverageType: BeverageType
    let subtype: BeverageSubtype?
    let producer: String?
    let color: WineColor?
    let vintage: Int?
    let estimatedPrice: Double?
    var isFavorite: Bool
    let tastingDate: Date?
    let rating: Int?
    // Optional so a dashboard cached before the drawn labels still decodes.
    var labelFamily: BottleArtwork.LabelFamily? = nil
    /// The real label as the scan read it, absent for a wine never scanned.
    var labelTraits: BottleArtwork.LabelTraits? = nil
    var appellation: String? = nil
    /// Where the wine comes from, as the sheet shows it: the home picks the same
    /// landscape. Optional so a dashboard cached before it still decodes.
    var region: String? = nil
    var country: String? = nil
    var classification: String? = nil
    // Optional so a dashboard cached before the vignettes' column still decodes.
    /// The slot of this wine, or of an identical bottle; nil when none is stored.
    var position: String? = nil
    /// False when that bottle stands in a cellar without slots, then named.
    var hasSlot = true
    var cellarName: String? = nil
    var drinkUntil: Int? = nil
    /// How many identical bottles the cellars hold.
    var stock: Int? = nil
}

extension DashboardShelfWine {
    /// The line under a favourite's name: the domain when it is not the name itself,
    /// else the appellation, else the colour or the kind ("Effervescent", "Rouge",
    /// "Bière"); never a word the name already says.
    var caption: String? {
        Self.caption(name: name, producer: producer, appellation: appellation, beverageType: beverageType, subtype: subtype, color: color)
    }

    static func caption(
        name: String,
        producer: String?,
        appellation: String?,
        beverageType: BeverageType,
        subtype: BeverageSubtype?,
        color: WineColor?
    ) -> String? {
        let kind = subtype?.label ?? (beverageType == .wine ? color?.label : nil) ?? beverageType.label
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return [producer, appellation, kind]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty && $0.compare(trimmedName, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame }
    }
}

struct DashboardWine: Codable, Identifiable, Sendable {
    let id: String
    let name: String
    let beverageType: BeverageType
    let subtype: BeverageSubtype?
    let producer: String?
    let color: WineColor?
    let vintage: Int?
    let notes: String?
    let isFavorite: Bool
    let position: String
    /// False in a cellar without slots: the cellar's name alone is shown.
    var hasSlot = true
    /// The name given to the bottle’s cellar. An unnamed primary cellar uses the app’s default.
    var cellarName: String? = nil
    /// The size of that cellar's grid, to draw where the bottle stands in it.
    var cellarRows: Int? = nil
    var cellarCols: Int? = nil
    let urgent: Bool
    // Optional so a dashboard cached before the hero's drinking window still decodes.
    var drinkFrom: Int? = nil
    let drinkUntil: Int?
    // Optional so a dashboard cached before the drawn labels still decodes.
    var labelFamily: BottleArtwork.LabelFamily? = nil
    /// The real label as the scan read it, absent for a wine never scanned.
    var labelTraits: BottleArtwork.LabelTraits? = nil
    var appellation: String? = nil
    /// Where the wine comes from, as the sheet shows it: the home picks the same
    /// landscape. Optional so a dashboard cached before it still decodes.
    var region: String? = nil
    var country: String? = nil
    var classification: String? = nil
    // Optional so a dashboard cached before the vignettes' column still decodes.
    var estimatedPrice: Double? = nil
    /// How many identical bottles the cellars hold.
    var stock: Int? = nil
}

extension DashboardWine {
    func with(isFavorite: Bool) -> DashboardWine {
        DashboardWine(
            id: id, name: name, beverageType: beverageType, subtype: subtype, producer: producer,
            color: color, vintage: vintage, notes: notes, isFavorite: isFavorite, position: position, hasSlot: hasSlot,
            cellarName: cellarName, cellarRows: cellarRows, cellarCols: cellarCols, urgent: urgent,
            drinkFrom: drinkFrom, drinkUntil: drinkUntil, labelFamily: labelFamily, labelTraits: labelTraits,
            appellation: appellation, region: region, country: country, classification: classification, estimatedPrice: estimatedPrice, stock: stock
        )
    }
}

extension DashboardShelfWine {
    /// The slot, or the cellar's name when it keeps none.
    var place: BottlePlace? {
        position.map { hasSlot ? .slot($0) : .cellar(cellarName ?? String(localized: "Cave principale")) }
    }

    /// A ready wine just made a favourite, until the server's own list answers.
    init(_ wine: DashboardWine) {
        self.init(
            id: wine.id, name: wine.name, beverageType: wine.beverageType, subtype: wine.subtype,
            producer: wine.producer, color: wine.color, vintage: wine.vintage,
            estimatedPrice: wine.estimatedPrice, isFavorite: true, tastingDate: nil, rating: nil,
            labelFamily: wine.labelFamily, labelTraits: wine.labelTraits,
            appellation: wine.appellation, region: wine.region, country: wine.country,
            classification: wine.classification,
            position: wine.position, hasSlot: wine.hasSlot, cellarName: wine.cellarName, drinkUntil: wine.drinkUntil, stock: wine.stock
        )
    }
}

struct DashboardEntry: Codable, Sendable {
    let wine: DashboardEntryWine
    let place: BottlePlace
    let date: Date
    let rating: Int?
}

struct DashboardEntryWine: Codable, Sendable {
    let id: String
    let name: String
    let beverageType: BeverageType
    let color: WineColor?
    let vintage: Int?
}

struct DashboardHistoryEvent: Codable, Identifiable, Sendable {
    let type: String
    let date: Date
    let wineId: String
    let wineName: String
    let wineBeverageType: BeverageType
    let wineSubtype: BeverageSubtype?
    let wineColor: WineColor?
    let wineVintage: Int?
    /// The slot, or the name of a cellar without slots; empty for a scan.
    let place: BottlePlace
    let rating: Int?
    /// The household member behind the move, nil when it was you.
    let memberName: String?
    /// The wine's producer; optional so a dashboard cached before it existed still decodes.
    var producer: String? = nil
    var labelFamily: BottleArtwork.LabelFamily? = nil
    /// The real label as the scan read it, absent for a wine never scanned.
    var labelTraits: BottleArtwork.LabelTraits? = nil
    /// What one bottle cost, in euros; optional so a dashboard cached before it
    /// existed still decodes.
    var price: Double? = nil
    /// The cellar of the move, nil when it was not recorded; optional so a dashboard
    /// cached before it existed still decodes.
    var cellar: MovementCellar? = nil

    var id: String { "\(type)-\(wineName)-\(date.timeIntervalSince1970)" }

    var isEntry: Bool { type == "in" }
    var hasLeftCellar: Bool { type == "out" }
}
