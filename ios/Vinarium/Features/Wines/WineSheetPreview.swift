import Foundation

/// What the screen a wine was tapped on already knows of it: enough to draw the
/// sheet's hero (its bottle, its name, where it comes from, its colours) the
/// moment the sheet is pushed, while its own request is on its way. The rest of
/// the sheet follows when that request lands.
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
}

extension WineSheetPreview {
    /// A row of the wine list, of the search or of the cellar.
    init(wine: Wine) {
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
            isFavorite: wine.isFavorite
        )
    }

    /// A bottle the home shows as ready to open.
    init(ready wine: DashboardWine) {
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
            isFavorite: wine.isFavorite
        )
    }

    /// A favourite on the home. Whether a bottle of it still stands in the cellar
    /// is the sheet's to say: its actions show once it has answered.
    init(favorite wine: DashboardFavorite) {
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
            rating: wine.rating,
            isFavorite: true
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
    /// wines, favorites, and recent activity so every row on the home draws its
    /// hero immediately on frame zero.
    func sheetPreview(for id: String) -> WineSheetPreview? {
        if let wine = readyToDrink.first(where: { $0.id == id }) { return .init(ready: wine) }
        if let wine = favorites.first(where: { $0.id == id }) { return .init(favorite: wine) }
        if let event = history.first(where: { $0.wineId == id }) { return .init(history: event) }
        return nil
    }
}
