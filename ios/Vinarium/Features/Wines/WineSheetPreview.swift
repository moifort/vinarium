import Foundation

/// What the screen a wine was tapped on already knows of it: enough to draw the
/// sheet's hero and all already-loaded facts, slot, location and notes the moment
/// the sheet is pushed, while its own request settles in the background.
struct WineSheetPreview: Sendable {
    let id: String
    let name: String
    var beverageType: BeverageType = .wine
    var subtype: BeverageSubtype? = nil
    var color: WineColor? = nil
    var producer: String? = nil
    var vintage: Int? = nil
    var appellation: String? = nil
    var region: String? = nil
    var country: String? = nil
    var classification: String? = nil
    var labelFamily: BottleArtwork.LabelFamily? = nil
    var labelTraits: BottleArtwork.LabelTraits? = nil
    /// Whether the bottle stands in the cellar: its actions show under the hero.
    var isInCellar: Bool = false
    var rating: Int? = nil
    var isFavorite = false
    /// Whether the row knew where the wine comes from. A row of the activity list
    /// does not: the sheet then waits for the wine before it shows a landscape,
    /// rather than showing the plain vineyard and swapping it.
    var knowsOrigin: Bool = true
    var alcoholContent: Double? = nil
    var purchasePrice: Double? = nil
    var purchaseDate: String? = nil
    var grapeVarieties: [String] = []
    var ownerName: String? = nil
    var notes: String? = nil
    var latitude: Double? = nil
    var longitude: Double? = nil
    var placeName: String? = nil
    var giftedBy: String? = nil
    var recommendedBy: String? = nil
    var recommendationComment: String? = nil
    var contacts: [String] = []
    var drinkFrom: Int? = nil
    var drinkUntil: Int? = nil
    var consumedDate: Date? = nil
    var slotPosition: String? = nil
    var slotDateIn: Date? = nil
    var slotCellarId: String? = nil
    var slotRowIndex: Int? = nil
    var slotColIndex: Int? = nil
    var slotCellarName: String? = nil
    var slotCellarRows: Int? = nil
    var slotCellarCols: Int? = nil
    /// The bottle stands in a cellar without slots: the sheet shows its name alone.
    var isSlotless = false
    var isMine: Bool = true
    /// True when the originating screen supplied rich detail fields so the sheet
    /// can render facts, slot and notes on frame zero instead of a blank spinner.
    var showsPreliminaryDetails: Bool = false
}

extension WineSheetPreview {
    /// Parses a grid position like "B4" into 0-based (row, col) indices.
    private static func slotIndices(from position: String) -> (row: Int, col: Int)? {
        let letters = position.prefix { $0.isLetter }
        guard letters.count == 1, let letter = letters.first?.asciiValue,
              letter >= 65, letter <= 90,
              let col = Int(position.dropFirst()), col >= 1
        else { return nil }
        return (Int(letter) - 65, col - 1)
    }

    /// A row of the wine list or of the search.
    init(wine: Wine) {
        let position: String? = if let row = wine.cellarRowLabel, let col = wine.cellarColLabel {
            "\(row)\(col)"
        } else {
            nil
        }
        self.init(
            id: wine.id,
            name: wine.name,
            beverageType: wine.beverageType,
            subtype: wine.subtype,
            color: wine.color,
            producer: wine.domain,
            vintage: wine.vintage,
            appellation: wine.appellation,
            region: wine.region,
            country: wine.country,
            classification: wine.classification,
            labelFamily: wine.labelFamily,
            labelTraits: wine.labelTraits,
            isInCellar: wine.isInCellar,
            rating: wine.rating,
            isFavorite: wine.isFavorite,
            alcoholContent: wine.alcoholContent,
            purchasePrice: wine.purchasePrice,
            purchaseDate: wine.purchaseDate,
            grapeVarieties: wine.grapeVarieties ?? [],
            ownerName: wine.ownerName,
            notes: wine.notes,
            latitude: wine.latitude,
            longitude: wine.longitude,
            placeName: wine.placeName,
            giftedBy: wine.giftedBy,
            recommendedBy: wine.recommendedBy,
            recommendationComment: wine.recommendationComment,
            contacts: wine.contacts ?? [],
            drinkFrom: wine.drinkFrom,
            drinkUntil: wine.drinkUntil,
            consumedDate: wine.consumedDate,
            slotPosition: position,
            slotCellarId: wine.cellarId,
            slotRowIndex: wine.cellarRow,
            slotColIndex: wine.cellarCol,
            isSlotless: wine.cellarHasSlot == false,
            isMine: wine.ownerName == nil,
            showsPreliminaryDetails: true
        )
    }

    /// A wine of the wines tab's first page.
    init(bottle: WinesShowcase.Bottle) {
        self.init(
            id: bottle.id, name: bottle.name, beverageType: bottle.beverageType, subtype: bottle.subtype,
            color: bottle.color, producer: bottle.producer, vintage: bottle.vintage,
            appellation: bottle.appellation, region: bottle.region, country: bottle.country,
            labelFamily: bottle.labelFamily, labelTraits: bottle.labelTraits
        )
    }

    /// A wine of the cave, opened on its first bottle and that bottle's slot.
    init(cuvee: CellarCuvee) {
        let wine = cuvee.wine
        let slot = cuvee.slots.first { $0.beverageId == wine.id } ?? cuvee.slots.first
        self.init(
            id: wine.id,
            name: wine.name,
            beverageType: wine.beverageType,
            subtype: wine.subtype,
            color: wine.color,
            producer: wine.domain,
            vintage: wine.vintage,
            appellation: wine.appellation,
            region: wine.region,
            country: wine.country,
            classification: wine.classification,
            labelFamily: wine.labelFamily,
            labelTraits: wine.labelTraits,
            isInCellar: true,
            rating: wine.rating,
            isFavorite: wine.isFavorite,
            // The bottle's own price, none when it has none: another's would mislead.
            purchasePrice: slot == nil ? wine.purchasePrice : slot?.price,
            drinkFrom: wine.drinkFrom,
            drinkUntil: wine.drinkUntil,
            slotPosition: slot.map { "\($0.rowLabel)\($0.colLabel)" },
            slotCellarId: slot?.cellarId,
            slotRowIndex: slot?.row,
            slotColIndex: slot?.col,
            isSlotless: slot?.hasSlot == false,
            showsPreliminaryDetails: true
        )
    }

    /// A bottle of the cellar grid, carrying its slot, cellar and entry date.
    init(bottle: CellarBottle) {
        let wine = bottle.wine
        let indices = Self.slotIndices(from: bottle.position)
        self.init(
            id: wine.id,
            name: wine.name,
            beverageType: wine.beverageType,
            subtype: wine.subtype,
            color: wine.color,
            producer: wine.domain,
            vintage: wine.vintage,
            appellation: wine.appellation,
            region: wine.region,
            country: wine.country,
            classification: wine.classification,
            labelFamily: wine.labelFamily,
            labelTraits: wine.labelTraits,
            isInCellar: true,
            rating: wine.rating,
            isFavorite: wine.isFavorite,
            purchasePrice: wine.purchasePrice,
            ownerName: bottle.ownerName,
            drinkFrom: wine.drinkFrom,
            drinkUntil: wine.drinkUntil,
            slotPosition: bottle.position,
            slotDateIn: bottle.createdAt,
            slotCellarId: bottle.cellarId,
            slotRowIndex: indices?.row,
            slotColIndex: indices?.col,
            isSlotless: !bottle.hasSlot,
            isMine: bottle.ownerName == nil,
            showsPreliminaryDetails: true
        )
    }

    /// A bottle the home shows as ready to open.
    init(ready wine: DashboardWine) {
        let indices = Self.slotIndices(from: wine.position)
        self.init(
            id: wine.id,
            name: wine.name,
            beverageType: wine.beverageType,
            subtype: wine.subtype,
            color: wine.color,
            producer: wine.producer,
            vintage: wine.vintage,
            appellation: wine.appellation,
            region: wine.region,
            country: wine.country,
            classification: wine.classification,
            labelFamily: wine.labelFamily,
            labelTraits: wine.labelTraits,
            isInCellar: true,
            isFavorite: wine.isFavorite,
            purchasePrice: wine.estimatedPrice,
            notes: wine.notes,
            drinkFrom: wine.drinkFrom,
            drinkUntil: wine.drinkUntil,
            slotPosition: wine.position,
            slotRowIndex: indices?.row,
            slotColIndex: indices?.col,
            slotCellarName: wine.cellarName,
            slotCellarRows: wine.cellarRows,
            slotCellarCols: wine.cellarCols,
            isSlotless: !wine.hasSlot,
            showsPreliminaryDetails: true
        )
    }

    /// A favorite or a recent tasting on the home. Whether a bottle of it still stands in the cellar
    /// is reflected when its stock is positive; the server confirms once it answers.
    init(shelf wine: DashboardShelfWine) {
        let inCellar = (wine.stock ?? 0) > 0
        let position = inCellar ? wine.position : nil
        let indices = position.flatMap(Self.slotIndices(from:))
        self.init(
            id: wine.id,
            name: wine.name,
            beverageType: wine.beverageType,
            subtype: wine.subtype,
            color: wine.color,
            producer: wine.producer,
            vintage: wine.vintage,
            appellation: wine.appellation,
            region: wine.region,
            country: wine.country,
            classification: wine.classification,
            labelFamily: wine.labelFamily,
            labelTraits: wine.labelTraits,
            isInCellar: inCellar,
            rating: wine.rating,
            isFavorite: wine.isFavorite,
            purchasePrice: wine.estimatedPrice,
            drinkUntil: wine.drinkUntil,
            consumedDate: wine.tastingDate,
            slotPosition: position,
            slotRowIndex: indices?.row,
            slotColIndex: indices?.col,
            slotCellarName: wine.cellarName,
            isSlotless: !wine.hasSlot,
            showsPreliminaryDetails: true
        )
    }
    /// A bottle recently added on the home's activity list.
    init(history event: DashboardHistoryEvent) {
        self.init(
            id: event.wineId,
            name: event.wineName,
            beverageType: event.wineBeverageType,
            subtype: event.wineSubtype,
            color: event.wineColor,
            producer: event.producer,
            vintage: event.wineVintage,
            labelFamily: event.labelFamily,
            labelTraits: event.labelTraits,
            isInCellar: event.isEntry,
            rating: event.rating,
            knowsOrigin: false
        )
    }
}

extension DashboardData {
    /// The hero of a wine the home shows, for the sheet it opens: checks ready
    /// wines, favorites, tastings and recent activity so every row on the home draws its
    /// hero immediately on frame zero.
    func sheetPreview(for id: String) -> WineSheetPreview? {
        if let wine = readyToDrink.first(where: { $0.id == id }) { return .init(ready: wine) }
        if let wine = favorites.first(where: { $0.id == id }) { return .init(shelf: wine) }
        if let wine = recentTastings.first(where: { $0.id == id }) { return .init(shelf: wine) }
        if let event = history.first(where: { $0.wineId == id }) { return .init(history: event) }
        return nil
    }
}
