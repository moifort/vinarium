import Foundation

extension DashboardCellar {
    static let sampleAddition = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 12))

    static let samples = [
        DashboardCellar(id: "main", name: nil, inventory: .init(
            capacity: 30, occupied: 13, bottles: [.red: 7, .white: 3, .rosé: 2, .sparkling: 1],
            vintages: [2015: 2, 2017: 1, 2019: 1, 2020: 4, 2021: 2, 2022: 1, 2023: 2]
        )),
        DashboardCellar(id: "garage", name: "Cave du garage", inventory: .init(
            capacity: 12, occupied: 5, bottles: [.red: 3, .white: 2],
            vintages: [2016: 1, 2019: 1, 2020: 1, 2021: 1, 2023: 1]
        )),
    ]

    /// Wines, then a cupboard of spirits alone.
    static let withSpirits = [
        samples[0],
        DashboardCellar(id: "placard", name: "Placard", isOpen: true, inventory: .init(
            slotless: 4, bottles: [.spirits: 4], kinds: [.whisky: 2, .gin: 1, .rum: 1], lastAddedAt: sampleAddition
        )),
    ]

    static let mixed = [
        DashboardCellar(id: "large", name: nil, inventory: .init(
            capacity: 10000, occupied: 9999, bottles: [.red: 9500, .unclassified: 1],
            vintages: [1945: 1, 2018: 9200, 2022: 299]
        )),
        DashboardCellar(id: "empty", name: "Cave vide", inventory: .init(capacity: 1)),
        DashboardCellar(id: "beer", name: "Bières", inventory: .init(
            capacity: 6, occupied: 6, bottles: [.beers: 6], lastAddedAt: sampleAddition
        )),
        DashboardCellar(id: "single", name: "La petite cave de la maison de campagne", inventory: .init(
            capacity: 1, occupied: 1, bottles: [.white: 1], vintages: [2019: 1]
        )),
    ]
}

extension DashboardPage.Content {
    /// The sample's moves, all in one cellar; nil in a household that has no other.
    private static func moves(in cellar: MovementCellar?) -> [HomeWineList.Item] {
        sample.recent.map { move in
            var move = move
            move.cellar = cellar
            return move
        }
    }

    static let singleCellar = DashboardPage.Content(
        figures: .init(bottleCount: 13, readyCount: 5, favoriteCount: 4, totalValue: 1850),
        cellars: [DashboardCellar.samples[0]], featured: Array(sample.featured.prefix(3)),
        tastings: sample.tastings, recent: moves(in: nil), favorites: sample.favorites
    )

    static let withSpirits = DashboardPage.Content(
        figures: .init(bottleCount: 17, readyCount: 5, favoriteCount: 4, totalValue: 1850),
        cellars: DashboardCellar.withSpirits, featured: Array(sample.featured.prefix(3)),
        tastings: sample.tastings, recent: moves(in: .init(id: "main", name: nil)), favorites: sample.favorites
    )

    static let mixedCellars = DashboardPage.Content(
        figures: .init(bottleCount: 10006, readyCount: 0, favoriteCount: 0, totalValue: 0),
        cellars: DashboardCellar.mixed, featured: [], tastings: [], recent: [], favorites: []
    )
}

#if DEBUG
extension DashboardPage.Content {
    private static func cellarStats(
        _ inventory: DashboardCellar.Inventory, pendingSetup: DashboardCellar.Setup? = nil
    ) -> Self {
        .init(
            figures: .init(bottleCount: inventory.occupied, readyCount: 5, favoriteCount: 4, totalValue: 1850),
            cellars: [.init(id: "main", name: nil, inventory: inventory, pendingSetup: pendingSetup)],
            featured: singleCellar.featured, tastings: sample.tastings, recent: singleCellar.recent, favorites: sample.favorites
        )
    }

    static let cellarRack = cellarStats(.init(
        capacity: 48, occupied: 38, bottles: [.red: 21, .white: 9, .rosé: 5, .sparkling: 3],
        vintages: [1985: 2, 2016: 5, 2017: 3, 2018: 4, 2019: 8, 2020: 7, 2021: 5, 2022: 3, 2023: 1]
    ))

    static let unconfiguredCellar = cellarStats(.init(
        capacity: 48, occupied: 38, bottles: [.red: 17, .white: 15, .rosé: 1, .sparkling: 5],
        vintages: [2011: 2, 2012: 1, 2013: 2, 2015: 6, 2016: 10, 2017: 5, 2018: 3, 2019: 6, 2020: 3]
    ), pendingSetup: .init(id: "main", rows: 6, cols: 8, zones: 1))

    static let largeCellar = cellarStats(.init(
        capacity: 1440, occupied: 1248, bottles: [.red: 706, .white: 322, .rosé: 145, .sparkling: 75],
        vintages: [2015: 41, 2016: 75, 2017: 92, 2018: 125, 2019: 216, 2020: 280, 2021: 185, 2022: 158, 2023: 76]
    ))

    static let deepCellar = cellarStats(.init(
        capacity: 12400, occupied: 12345, bottles: [.red: 7130, .white: 3100, .rosé: 1410, .sparkling: 705],
        vintages: [2008: 140, 2009: 180, 2015: 730, 2016: 1050, 2017: 1820, 2018: 2100,
                   2019: 2500, 2020: 1960, 2021: 1120, 2022: 745]
    ))

    /// A grid beside a cupboard without slots, and a spirit of the cupboard on each list.
    static let withCupboard = DashboardPage.Content(
        figures: .init(bottleCount: 25, readyCount: 5, favoriteCount: 4, totalValue: 2140),
        cellars: [
            DashboardCellar.samples[0],
            DashboardCellar(id: "placard", name: "Placard", isOpen: true, inventory: .init(
                slotless: 12, bottles: [.spirits: 9, .beers: 2, .others: 1],
                kinds: [.whisky: 4, .rum: 2, .gin: 2],
                lastAddedAt: DashboardCellar.sampleAddition
            )),
        ],
        featured: [
            .init(
                id: "nikka", beverageType: .spirit, subtype: .whisky, color: nil, producer: "Nikka",
                name: "Nikka From The Barrel", vintage: nil, urgent: false, drinkUntil: nil, position: "A1",
                hasSlot: false, cellarName: "Placard", hasMultipleCellars: true, stock: 2, country: "Japon"
            ),
        ] + sample.featured.prefix(2),
        tastings: sample.tastings,
        recent: [
            .init(
                id: "in-nikka", wineId: "nikka", beverageType: .spirit, subtype: .whisky, color: nil,
                producer: "Nikka", name: "Nikka From The Barrel", vintage: nil, position: .cellar("Placard"), date: .now
            ),
        ] + zip(sample.recent, [-9, -34]).map { move, days in
            var move = move
            move.date = Calendar.current.date(byAdding: .day, value: days, to: .now)
            return move
        },
        favorites: sample.favorites
    )

    /// The "À racheter" shelf's wines, for its gallery screen: the home no longer shows it.
    static let rebuySample: [RebuyWine] = [
            .init(id: "rose", name: "Bandol Rosé", producer: "Domaine Tempier",
                  vintage: 2025, color: .rosé, isFavorite: true, estimatedPrice: 26, rating: 5, labelFamily: .provence),
            .init(id: "lulu", name: "Lulu et Lucien", producer: "Domaine Tempier",
                  vintage: 2023, color: .red, isFavorite: false, estimatedPrice: 43.99, rating: 4, labelFamily: .south),
            .init(id: "charmes", name: "Les Charmes", producer: "Domaine Roulot",
                  vintage: 2019, color: .white, isFavorite: false, estimatedPrice: 0, rating: 5, labelFamily: .burgundy),
    ]

    static var sampleOffers: [String: RebuyOffer] {
        let retailer = "La Compagnie des Bonnes Bouteilles"
        let base = "https://lacompagniedesbonnesbouteilles.fr/produit/"
        guard let rose = URL(string: base + "vin-rose-domaine-tempier-bandol-rose-2025-75cl/"),
              let lulu = URL(string: base + "vin-rouge-domaine-tempier-bandol-rouge-lulu-et-lucien-2023-75cl/")
        else { return [:] }
        return [
            "rose": RebuyOffer(merchant: retailer, url: rose, euroCents: 2990, checkedAt: .now),
            "lulu": RebuyOffer(merchant: retailer, url: lulu, euroCents: 4990, checkedAt: .now.addingTimeInterval(-21600)),
        ].filter { $0.value.isFresh }
    }
}
#endif
