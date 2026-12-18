import Foundation

extension DashboardCellar {
    static let samples = [
        DashboardCellar(id: "main", name: nil, inventory: .init(
            capacity: 30, occupied: 13, wines: [.red: 7, .white: 3, .rosé: 2, .sparkling: 1],
            vintages: [2015: 2, 2017: 1, 2019: 1, 2020: 4, 2021: 2, 2022: 1, 2023: 2]
        )),
        DashboardCellar(id: "garage", name: "Cave du garage", inventory: .init(
            capacity: 12, occupied: 5, wines: [.red: 3, .white: 2],
            vintages: [2016: 1, 2019: 1, 2020: 1, 2021: 1, 2023: 1]
        )),
    ]

    static let mixed = [
        DashboardCellar(id: "large", name: nil, inventory: .init(
            capacity: 10000, occupied: 9999, wines: [.red: 9500, .unclassified: 1],
            vintages: [1945: 1, 2018: 9200, 2022: 299]
        )),
        DashboardCellar(id: "empty", name: "Cave vide", inventory: .init(capacity: 1)),
        DashboardCellar(id: "beer", name: "Bières", inventory: .init(capacity: 6, occupied: 6)),
        DashboardCellar(id: "single", name: "La petite cave de la maison de campagne", inventory: .init(
            capacity: 1, occupied: 1, wines: [.white: 1], vintages: [2019: 1]
        )),
    ]
}

extension DashboardPage.Content {
    static let singleCellar = DashboardPage.Content(
        figures: .init(bottleCount: 13, readyCount: 5, favoriteCount: 4, totalValue: 1850),
        cellars: [DashboardCellar.samples[0]], featured: Array(sample.featured.prefix(3)),
        recent: sample.recent, favorites: sample.favorites
    )

    static let mixedCellars = DashboardPage.Content(
        figures: .init(bottleCount: 10006, readyCount: 0, favoriteCount: 0, totalValue: 0),
        cellars: DashboardCellar.mixed, featured: [], recent: [], favorites: []
    )
}

#if DEBUG
extension DashboardPage.Content {
    static let rebuySample = DashboardPage.Content(
        figures: sample.figures, cellars: sample.cellars, featured: sample.featured,
        recent: sample.recent, favorites: sample.favorites,
        rebuy: [
            .init(id: "rose", name: "Bandol Rosé", producer: "Domaine Tempier",
                  vintage: 2025, color: .rosé, rating: 5, labelFamily: .provence),
            .init(id: "lulu", name: "Lulu et Lucien", producer: "Domaine Tempier",
                  vintage: 2023, color: .red, rating: 4, labelFamily: .south),
            .init(id: "charmes", name: "Les Charmes", producer: "Domaine Roulot",
                  vintage: 2019, color: .white, rating: 4, labelFamily: .burgundy),
        ]
    )

    static var sampleOffers: [String: RebuyOffer] {
        let retailer = "La Compagnie des Bonnes Bouteilles"
        let base = "https://lacompagniedesbonnesbouteilles.fr/produit/"
        guard let rose = URL(string: base + "vin-rose-domaine-tempier-bandol-rose-2025-75cl/"),
              let lulu = URL(string: base + "vin-rouge-domaine-tempier-bandol-rouge-lulu-et-lucien-2023-75cl/")
        else { return [:] }
        return [
            "rose": RebuyOffer(merchant: retailer, url: rose, euroCents: 2990, checkedAt: .now),
            "lulu": RebuyOffer(merchant: retailer, url: lulu, euroCents: 4399, checkedAt: .now),
        ]
    }
}
#endif
