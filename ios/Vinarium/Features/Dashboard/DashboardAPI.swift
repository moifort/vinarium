import Apollo
import Foundation

enum DashboardAPI {
    static func rebuyOffers() async throws -> [String: RebuyOffer] {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo, query: VinariumGraphQL.RebuyOffersQuery()
        )
        var offers: [String: RebuyOffer] = [:]
        for wine in data.dashboard.rebuy {
            guard let quote = wine.offer, quote.euroCents > 0,
                  let date = GraphQLHelpers.parseISO8601(quote.checkedAt),
                  let url = URL(string: quote.url), url.scheme == "https",
                  url.host == "lacompagniedesbonnesbouteilles.fr", url.port == nil,
                  url.user == nil, url.password == nil, url.path.hasPrefix("/produit/")
            else { continue }
            offers[wine.id] = RebuyOffer(
                merchant: quote.merchant, url: url, euroCents: quote.euroCents, checkedAt: date
            )
        }
        return offers
    }

    static func getData() async throws -> DashboardData {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.DashboardQuery()
        )
        let d = data.dashboard
        // Share the household's cellars with the wine detail cache so sheets
        // opened from the home know every cellar's name and grid size on frame zero.
        WineDetailCache.shared.updateCellars(
            data.cellars.enumerated().map { index, cellar in
                CellarSummary(
                    id: cellar.id,
                    name: cellar.name,
                    isPrimary: index == 0,
                    isOpen: cellar.layout == .open,
                    rows: cellar.rows,
                    cols: cellar.cols
                )
            }
        )
        // The journal only prefixes positions with a name in multi-cellar households.
        let cellars = data.cellars.map { (id: $0.id, name: $0.name) }
        // A bottle without a cellar ID can only be placed when there is one choice.
        func cellar(for id: String?) -> VinariumGraphQL.DashboardQuery.Data.Cellar? {
            data.cellars.first { $0.id == id } ?? (data.cellars.count == 1 ? data.cellars.first : nil)
        }
        func shelfWine(_ wine: VinariumGraphQL.DashboardShelfWine) -> DashboardShelfWine {
            DashboardShelfWine(
                id: wine.id,
                name: wine.name,
                beverageType: BeverageType(graphql: wine.beverageType),
                subtype: wine.subtype.flatMap { BeverageSubtype(graphql: $0) },
                producer: wine.producer,
                color: wine.color.map { WineColor(graphql: $0) },
                vintage: wine.vintage,
                estimatedPrice: wine.estimatedPrice,
                isFavorite: wine.isFavorite,
                tastingDate: wine.tastingDate.flatMap { GraphQLHelpers.parseISO8601($0) },
                rating: wine.rating.map { Int($0) },
                labelFamily: BottleArtwork.LabelFamily(graphql: wine.labelFamily),
                labelTraits: BottleArtwork.LabelTraits(wine.labelTraits?.fragments.labelTraitsFields),
                appellation: wine.appellation,
                region: wine.region,
                country: wine.country,
                classification: wine.classification,
                position: wine.position,
                hasSlot: wine.hasSlot ?? true,
                cellarName: cellar(for: wine.cellarId)?.name,
                drinkUntil: wine.drinkUntil,
                stock: wine.stock
            )
        }
        let statistics = Dictionary(d.cellarStatistics.map { ($0.cellarId, $0) }, uniquingKeysWith: { first, _ in first })
        return DashboardData(
            bottleCount: d.bottleCount,
            capacity: d.capacity,
            cellars: data.cellars.compactMap { cellar in
                guard let stats = statistics[cellar.id] else { return nil }
                let isOpen = cellar.layout == .open
                return DashboardCellar(
                    id: cellar.id, name: cellar.name, isOpen: isOpen,
                    inventory: .init(
                        capacity: isOpen ? 0 : cellar.rows * cellar.cols,
                        occupied: isOpen ? 0 : stats.occupied, slotless: isOpen ? stats.occupied : 0,
                        bottles: [.red: stats.red, .white: stats.white, .rosé: stats.rose,
                                  .sparkling: stats.sparkling, .unclassified: stats.unclassified,
                                  .spirits: stats.spirits, .beers: stats.beers, .others: stats.others],
                        kinds: Dictionary(
                            (stats.spiritTypes.map { ($0.subtype, $0.count) } + stats.beerTypes.map { ($0.subtype, $0.count) })
                                .compactMap { subtype, count in BeverageSubtype(graphql: subtype).map { ($0, count) } },
                            uniquingKeysWith: +
                        ),
                        vintages: Dictionary(stats.vintages.map { ($0.year, $0.count) }, uniquingKeysWith: +),
                        lastAddedAt: stats.lastAddedAt.flatMap(GraphQLHelpers.parseISO8601)
                    ),
                    pendingSetup: cellar.isConfigured || isOpen ? nil : .init(
                        id: cellar.id, rows: cellar.rows, cols: cellar.cols, zones: cellar.zones
                    )
                )
            },
            totalValue: d.totalValue,
            readyToDrinkCount: d.readyToDrinkCount,
            favoriteCount: d.favoriteCount,
            readyToDrink: d.readyToDrink.map {
                let cellar = cellar(for: $0.cellarId)
                return DashboardWine(
                    id: $0.id,
                    name: $0.name,
                    beverageType: BeverageType(graphql: $0.beverageType),
                    subtype: $0.subtype.flatMap { BeverageSubtype(graphql: $0) },
                    producer: $0.producer,
                    color: $0.color.map { WineColor(graphql: $0) },
                    vintage: $0.vintage,
                    notes: $0.notes,
                    isFavorite: $0.isFavorite,
                    position: $0.position,
                    hasSlot: $0.hasSlot,
                    cellarName: cellar?.name,
                    cellarRows: cellar?.rows,
                    cellarCols: cellar?.cols,
                    urgent: $0.urgent,
                    drinkFrom: $0.drinkFrom,
                    drinkUntil: $0.drinkUntil,
                    labelFamily: BottleArtwork.LabelFamily(graphql: $0.labelFamily),
                    labelTraits: BottleArtwork.LabelTraits($0.labelTraits?.fragments.labelTraitsFields),
                    appellation: $0.appellation,
                    region: $0.region,
                    country: $0.country,
                    classification: $0.classification,
                    estimatedPrice: $0.estimatedPrice,
                    stock: $0.stock
                )
            },
            favorites: d.favorites.map { shelfWine($0.fragments.dashboardShelfWine) },
            recentTastings: d.recentTastings.map { shelfWine($0.fragments.dashboardShelfWine) },
            lastBottle: d.lastBottle.map {
                DashboardEntry(
                    wine: DashboardEntryWine(
                        id: $0.wine.id,
                        name: $0.wine.name,
                        beverageType: BeverageType(graphql: $0.wine.beverageType),
                        color: $0.wine.color.map { WineColor(graphql: $0) },
                        vintage: $0.wine.vintage
                    ),
                    place: CellarPositionLabel.place($0.position, hasSlot: $0.hasSlot, cellarId: $0.cellarId, cellars: cellars),
                    date: GraphQLHelpers.parseISO8601($0.date) ?? Date(),
                    rating: nil
                )
            },
            lastExit: d.lastExit.map { mapHistory($0) },
            history: d.history.map { mapHistory($0) },
            hasMultipleCellars: cellars.count > 1,
            rebuy: d.rebuy.map {
                RebuyWine(
                    id: $0.id, name: $0.name, producer: $0.producer, vintage: $0.vintage,
                    color: $0.color.map { WineColor(graphql: $0) },
                    isFavorite: $0.isFavorite, estimatedPrice: $0.estimatedPrice, rating: $0.rating,
                    labelFamily: BottleArtwork.LabelFamily(graphql: $0.labelFamily),
                    cuvee: $0.cuvee, appellation: $0.appellation,
                    subtype: $0.subtype.flatMap { BeverageSubtype(graphql: $0) },
                    labelTraits: BottleArtwork.LabelTraits($0.labelTraits?.fragments.labelTraitsFields)
                )
            }
        )
    }
}

private func mapHistory<T: DashboardJournalEvent>(_ e: T) -> DashboardHistoryEvent {
    DashboardHistoryEvent(
        type: e.eventType,
        date: GraphQLHelpers.parseISO8601(e.dateString) ?? Date(),
        wineId: e.wineIdString,
        wineName: e.wineNameString,
        wineBeverageType: e.wineBeverageTypeValue,
        wineSubtype: e.wineSubtypeValue,
        wineColor: e.wineColorValue,
        wineVintage: e.wineVintageValue,
        place: e.placeValue,
        rating: nil,
        memberName: e.memberNameValue,
        producer: e.producerValue,
        labelFamily: e.labelFamilyValue,
        labelTraits: e.labelTraitsValue,
        price: e.winePriceValue,
        cellar: e.cellarValue
    )
}

protocol DashboardJournalEvent {
    var eventType: String { get }
    var dateString: String { get }
    var wineIdString: String { get }
    var wineNameString: String { get }
    var wineBeverageTypeValue: BeverageType { get }
    var wineSubtypeValue: BeverageSubtype? { get }
    var wineColorValue: WineColor? { get }
    var wineVintageValue: Int? { get }
    /// The slot, or the name of a cellar without slots.
    var placeValue: BottlePlace { get }
    var cellarValue: MovementCellar? { get }
    /// The household member behind the move, nil when it was you.
    var memberNameValue: String? { get }
    var producerValue: String? { get }
    var labelFamilyValue: BottleArtwork.LabelFamily? { get }
    var labelTraitsValue: BottleArtwork.LabelTraits? { get }
    /// What one bottle cost, in euros, nil when unpriced.
    var winePriceValue: Double? { get }
}

extension VinariumGraphQL.DashboardQuery.Data.Dashboard.LastExit: DashboardJournalEvent {
    var eventType: String {
        switch type {
        case .case(.in): return "in"
        case .case(.out): return "out"
        case .case(.scan): return "scan"
        case .unknown: return "unknown"
        }
    }
    var dateString: String { date }
    var wineIdString: String { beverageId }
    var wineNameString: String { beverageName }
    var wineBeverageTypeValue: BeverageType { BeverageType(graphql: wineBeverageType) }
    var wineSubtypeValue: BeverageSubtype? { wineSubtype.flatMap { BeverageSubtype(graphql: $0) } }
    var wineColorValue: WineColor? { wineColor.map { WineColor(graphql: $0) } }
    var wineVintageValue: Int? { wineVintage }
    var placeValue: BottlePlace { .journal(position, hasSlot: hasSlot, cellarName: cellarName) }
    var cellarValue: MovementCellar? { MovementCellar(id: cellarId, name: cellarName) }
    var memberNameValue: String? { actor.isMine ? nil : actor.displayName }
    var producerValue: String? { beverageProducer }
    var labelFamilyValue: BottleArtwork.LabelFamily? { BottleArtwork.LabelFamily(graphql: wineLabelFamily) }
    var labelTraitsValue: BottleArtwork.LabelTraits? { BottleArtwork.LabelTraits(wineLabelTraits?.fragments.labelTraitsFields) }
    var winePriceValue: Double? { winePrice }
}

extension VinariumGraphQL.DashboardQuery.Data.Dashboard.History: DashboardJournalEvent {
    var eventType: String {
        switch type {
        case .case(.in): return "in"
        case .case(.out): return "out"
        case .case(.scan): return "scan"
        case .unknown: return "unknown"
        }
    }
    var dateString: String { date }
    var wineIdString: String { beverageId }
    var wineNameString: String { beverageName }
    var wineBeverageTypeValue: BeverageType { BeverageType(graphql: wineBeverageType) }
    var wineSubtypeValue: BeverageSubtype? { wineSubtype.flatMap { BeverageSubtype(graphql: $0) } }
    var wineColorValue: WineColor? { wineColor.map { WineColor(graphql: $0) } }
    var wineVintageValue: Int? { wineVintage }
    var placeValue: BottlePlace { .journal(position, hasSlot: hasSlot, cellarName: cellarName) }
    var cellarValue: MovementCellar? { MovementCellar(id: cellarId, name: cellarName) }
    var memberNameValue: String? { actor.isMine ? nil : actor.displayName }
    var producerValue: String? { beverageProducer }
    var labelFamilyValue: BottleArtwork.LabelFamily? { BottleArtwork.LabelFamily(graphql: wineLabelFamily) }
    var labelTraitsValue: BottleArtwork.LabelTraits? { BottleArtwork.LabelTraits(wineLabelTraits?.fragments.labelTraitsFields) }
    var winePriceValue: Double? { winePrice }
}
