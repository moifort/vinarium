import Foundation

extension WinesShowcase {
    /// The approved mockup's page, for the previews and the debug gallery: mostly wine.
    static let preview = WinesShowcase(
        figures: Figures(drinks: 106, tastings: 110, countries: 7, favorites: 20),
        mainDrink: .wine,
        gifts: [.pierrelles, .mouches],
        ratings: previewRatings,
        kinds: [.red, .white, .sparkling, .sweet, .spirit, .rose, .beer],
        recommended: previewAdvice,
        yearAgo: [
            .init(bottle: .pavillon, date: aYearAgo(1), rating: 5, contacts: ["Camille", "Paul"]),
            .init(bottle: .hune, date: aYearAgo(3), rating: 5, contacts: ["Marie"]),
            .init(bottle: .pierrelles, date: aYearAgo(6), rating: 4),
        ],
        sections: [regionSection]
    )

    static let previewBeer = WinesShowcase(
        figures: Figures(drinks: 94, tastings: 102, countries: 9, favorites: 16),
        mainDrink: .beer,
        gifts: [.chouffe, .pierrelles],
        ratings: previewRatings,
        kinds: [.beer, .red, .spirit, .white],
        recommended: [
            .init(bottle: .chouffe, person: "Hugo", comment: "Légère et fruitée. Parfaite après le marché."),
            previewAdvice[0],
        ],
        yearAgo: [.init(bottle: .chouffe, date: aYearAgo(1), rating: 4, contacts: ["Hugo", "Léa"])],
        sections: [beerSection]
    )

    static let previewSpirits = WinesShowcase(
        figures: Figures(drinks: 79, tastings: 57, countries: 8, favorites: 12),
        mainDrink: .spirit,
        gifts: [.oaked, .brut],
        ratings: previewRatings,
        kinds: [.spirit, .red, .beer, .sake, .white],
        recommended: [.init(bottle: .lagavulin, person: "Camille", comment: "Pour un soir d’hiver, avec du chocolat noir.")],
        yearAgo: [
            .init(bottle: .oaked, date: aYearAgo(1), rating: 3, contacts: ["Paul"]),
            .init(bottle: .hune, date: aYearAgo(3), rating: 5, contacts: ["Marie"]),
        ],
        sections: [spiritSection]
    )

    static let previewEverything: WinesShowcase = {
        var showcase = preview
        showcase.figures = Figures(drinks: 279, tastings: 240, countries: 14, favorites: 38)
        showcase.gifts = [.brut, .chouffe]
        showcase.kinds = [.beer, .red, .spirit, .white, .rose, .sparkling, .sake, .sweet, .cider, .other]
        showcase.sections = [regionSection, beerSection, spiritSection]
        return showcase
    }()

    /// Every beer and spirit style, to check each landscape under its name.
    static let previewStyles = WinesShowcase(
        sections: [
            Section(drink: .beer, cards: BeverageSubtype.allowed(for: .beer).map { .style(.beer, $0) }),
            Section(drink: .spirit, cards: BeverageSubtype.allowed(for: .spirit).map { .style(.spirit, $0) }),
        ]
    )

    private static let previewRatings: [RatingLevel] = [
        .init(stars: 5, count: 3), .init(stars: 4, count: 4), .init(stars: 3, count: 2),
    ]
    private static let previewAdvice: [Advice] = [
        .init(bottle: .mouches, person: "Marie", comment: "Le blanc du mariage de Léa. À goûter absolument."),
        .init(bottle: .brut, person: "Paul", comment: "Fin, jamais lourd. Mon champagne d’apéritif."),
        .init(bottle: .lagavulin, person: "Camille"),
    ]
    private static let regionSection = Section(
        drink: .wine,
        cards: [
            .region("Bourgogne"), .region("Bordeaux"), .country("Italie", vineyard: "it-chianti"), .region("Rhône"),
            .region("Alsace"), .region("Provence"), .abroad(vineyard: "es-rioja"),
        ]
    )
    private static let beerSection = Section(
        drink: .beer, cards: [.blonde, .ipa, .amber, .blanche, .stout, .triple].map { .style(.beer, $0) }
    )
    private static let spiritSection = Section(
        drink: .spirit, cards: [.whisky, .rum, .gin, .cognac, .tequila].map { .style(.spirit, $0) }
    )

    private static func aYearAgo(_ days: Int) -> Date {
        let calendar = Calendar.current
        let lastYear = calendar.date(byAdding: .year, value: -1, to: .now) ?? .now
        return calendar.date(byAdding: .day, value: -days, to: lastYear) ?? .now
    }
}

extension WinesShowcase.Bottle {
    static let mouches = Self(id: "mou", name: "Clos des Mouches", color: .white, producer: "Joseph Drouhin", vintage: 2019, appellation: "Beaune", region: "Bourgogne", country: "France", labelFamily: .burgundy)
    static let brut = Self(id: "bru", name: "Brut Réserve", subtype: .sparkling, color: .white, producer: "Billecart-Salmon", appellation: "Champagne", region: "Champagne", country: "France", labelFamily: .champagne)
    static let lagavulin = Self(id: "lag", name: "Lagavulin 16", beverageType: .spirit, subtype: .whisky, producer: "Lagavulin", country: "Écosse", labelFamily: .spirit)
    static let oaked = Self(id: "mak", name: "46 French Oaked", beverageType: .spirit, subtype: .whisky, producer: "Maker’s Mark", country: "États-Unis", labelFamily: .spirit)
    static let chouffe = Self(id: "cho", name: "La Chouffe", beverageType: .beer, subtype: .blonde, producer: "Brasserie d’Achouffe", country: "Belgique")
    static let pavillon = Self(id: "pav", name: "Pavillon Rouge", color: .red, producer: "Château Margaux", vintage: 2015, appellation: "Margaux", region: "Bordeaux", country: "France", labelFamily: .chateau)
    static let hune = Self(id: "hun", name: "Clos Sainte Hune", color: .white, producer: "Trimbach", vintage: 2019, region: "Alsace", country: "France", labelFamily: .alsace)
    static let pierrelles = Self(id: "pie", name: "Les Pierrelles", color: .red, producer: "Domaine Belle", vintage: 2020, region: "Rhône", country: "France", labelFamily: .rhone)
}
