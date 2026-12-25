import SwiftUI

/// One wine of the cave, drawn as a card on its rails.
enum CaveCuveeCard {
    struct Item: Identifiable, Equatable {
        /// The cuvée's key.
        let id: String
        /// The bottle the card opens.
        let wineId: String
        let artwork: HomeWineList.Item
        /// Precomputed bottle style so scrolling cards never recompute it or hit `Calendar.current`.
        let style: BottleArtwork.Style
        let title: String
        let subtitle: String?
        /// Every bottle's slot in the cellars shown, for grouping into row rails; a search
        /// keeps those it finds.
        var slots: [CuveeSlot]
        /// What a search reads of the wine.
        let facts: CaveSearchFacts
        var isFavorite = false
        /// What the wine's first bottle cost, or on a rail the bottle its card stands for,
        /// without cents, formatted once so scrolling cards never do it; nil when no price
        /// was entered.
        var price: String?
    }
}

extension CaveCuveeCard.Item {
    init(cuvee: CellarCuvee, year: Int = Calendar.current.component(.year, from: .now)) {
        let wine = cuvee.wine
        let producer = wine.listDomain
        let style = BottleArtwork.Style.of(
            id: wine.id, beverageType: wine.beverageType, subtype: wine.subtype, color: wine.color,
            family: wine.labelFamily, traits: wine.labelTraits, vintage: wine.vintage, year: year
        )
        let artwork = HomeWineList.Item(
            id: cuvee.key, wineId: wine.id, beverageType: wine.beverageType, subtype: wine.subtype,
            color: wine.color, producer: wine.domain, name: wine.name, vintage: wine.vintage,
            domain: producer, labelFamily: wine.labelFamily, labelTraits: wine.labelTraits,
            appellation: wine.appellation, classification: wine.classification,
            price: wine.purchasePrice
        )
        self.init(
            id: cuvee.key,
            wineId: wine.id,
            artwork: artwork,
            style: style,
            title: wine.name,
            subtitle: [wine.vintage.map(String.init), producer].compactMap(\.self).joined(separator: " · ").nilIfEmpty,
            slots: cuvee.slots,
            facts: CaveSearchFacts(wine),
            isFavorite: wine.isFavorite,
            price: artwork.priceTag
        )
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

extension CaveCuveeCard.Item {
    /// The same wine on the card of a bottle of its own price.
    func priced(_ euros: Double?) -> Self {
        var item = self
        item.price = HomeWineList.Item.priceTag(euros)
        return item
    }

    /// The rail the wine goes on in a cellar without slots: a wine's colour, or
    /// "Pétillant" whatever its colour; a spirit's own kind ("Whisky"); else the
    /// drink ("Bière"), as for a wine or a spirit nothing more is known of.
    var kind: String {
        switch artwork.beverageType {
        case .wine:
            artwork.subtype == .sparkling
                ? artwork.beverageType.kindLabel(.sparkling) : artwork.color?.label ?? artwork.beverageType.label
        case .spirit: artwork.beverageType.kindLabel(artwork.subtype)
        case .beer, .sake, .cider, .other: artwork.beverageType.label
        }
    }

    /// Where that rail stands: the wines first, always in the same order, then the other
    /// drinks, which share one rank.
    var kindRank: Int {
        guard artwork.beverageType == .wine else { return 5 }
        if artwork.subtype == .sparkling { return 3 }
        return switch artwork.color {
        case .red: 0
        case .white: 1
        case .rosé: 2
        case nil: 4
        }
    }

    static let cupboard: [CaveCuveeCard.Item] = CellarCuvee.cupboard.map {
        CaveCuveeCard.Item(cuvee: $0)
    }

    static let withCases: [CaveCuveeCard.Item] = CellarCuvee.withCases.map {
        CaveCuveeCard.Item(cuvee: $0)
    }

    static let wineCupboard: [CaveCuveeCard.Item] = CellarCuvee.wineCupboard.map {
        CaveCuveeCard.Item(cuvee: $0)
    }

    static let previews: [CaveCuveeCard.Item] = CellarCuvee.previews.map {
        CaveCuveeCard.Item(cuvee: $0)
    }
}
