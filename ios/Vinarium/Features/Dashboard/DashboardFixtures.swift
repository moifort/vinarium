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
