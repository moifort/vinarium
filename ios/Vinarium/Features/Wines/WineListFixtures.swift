import Foundation

extension Wine {
    /// The approved mockup's list, for the previews, the debug gallery and the tests.
    static let listPreviews: [Wine] = [
        preview(.init(id: "gin", name: "Boréal", beverageType: .spirit, subtype: .gin, producer: "Distillerie Boréal", region: "Gin", price: 46, labelFamily: .spirit), month: 0) {
            $0.consumedDate = .now
        },
        preview(.pavillon, price: 250, month: 0) {
            $0.rating = 5; $0.isFavorite = true; $0.cellarRowLabel = "B"; $0.cellarColLabel = 3
        },
        preview(.init(id: "ban", name: "Bandol Rosé", color: .rosé, producer: "Domaine Tempier", vintage: 2023, region: "Provence", country: "France"), price: 32, month: 0) {
            $0.rating = 4
        },
        preview(.mouches, price: 115, month: 0) { $0.isRecommended = true; $0.recommendedBy = "Marie" },
        preview(.init(id: "bar", name: "Cascina Francia", color: .red, producer: "Giacomo Conterno", vintage: 2019, region: "Piémont", country: "Italie"), price: 210, month: 1) {
            $0.isInCellar = true; $0.drinkUntil = 2045; $0.cellarRowLabel = "C"; $0.cellarColLabel = 1
        },
        preview(.chouffe, price: 3, month: 1) { $0.rating = 4 },
        preview(.pierrelles, price: 24, month: 1) {
            $0.isInCellar = true; $0.ownerName = "Marie-Alexandrine"; $0.cellarRowLabel = "D"; $0.cellarColLabel = 2
        },
        preview(.init(id: "lon", name: "Château La Sauvageonne Cuvée Les Oliviers", color: .red, producer: "Domaine de la Vieille Combe d’Orient", vintage: 2018, region: "Languedoc", country: "France"), price: 12_500, month: 2) {
            $0.rating = 3; $0.isFavorite = true; $0.isInCellar = true; $0.cellarHasSlot = false
        },
        preview(.lagavulin, month: 2) { _ in },
    ]

    private static func preview(
        _ bottle: WinesShowcase.Bottle, price: Double? = nil, month: Int, with change: (inout Wine) -> Void
    ) -> Wine {
        let date = Calendar.current.date(byAdding: .month, value: -month, to: .now) ?? .now
        var wine = Wine(id: bottle.id, name: bottle.name, createdAt: date, updatedAt: date)
        wine.beverageType = bottle.beverageType
        wine.subtype = bottle.subtype
        wine.color = bottle.color
        wine.domain = bottle.producer
        wine.vintage = bottle.vintage
        wine.appellation = bottle.appellation
        wine.region = bottle.region
        wine.country = bottle.country
        wine.purchasePrice = price ?? bottle.price
        wine.labelFamily = bottle.labelFamily
        change(&wine)
        return wine
    }
}

extension WineListContent.Group {
    static let previews = WineListContent.groups(of: Wine.listPreviews, sort: .recent)
    static let previewsByRating = WineListContent.groups(of: WineSort.rating.sorted(Wine.listPreviews), sort: .rating)
}
