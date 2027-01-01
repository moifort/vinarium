import Foundation

extension WinesShowcase {
    /// The approved mockup's page, for the previews and the debug gallery: mostly wine.
    static let preview = WinesShowcase(
        figures: Figures(drinks: 106, tastings: 110, countries: 7, favorites: 20, wishes: 5),
        mainDrink: .wine,
        best: .place(.init(card: .region("Bourgogne"), count: 31, average: 4.3), bottle: .charmes),
        gifts: [.pierrelles, .mouches],
        ratings: previewRatings,
        goodPrice: 38,
        bargains: previewBargains,
        domains: previewDomains,
        kinds: levels([.red, .white, .sparkling, .sweet, .spirit, .rose, .beer]),
        recommended: previewAdvice,
        yearAgo: [
            .init(bottle: .pavillon, date: aYearAgo(1), rating: 5, contacts: ["Camille", "Paul"]),
            .init(bottle: .hune, date: aYearAgo(3), rating: 5, contacts: ["Marie"]),
            .init(bottle: .pierrelles, date: aYearAgo(6), rating: 4),
        ],
        sections: [regionSection]
    )

    static let previewBeer = WinesShowcase(
        figures: Figures(drinks: 94, tastings: 102, countries: 9, favorites: 16, wishes: 2),
        mainDrink: .beer,
        best: .drink(.chouffe, stars: 5),
        gifts: [.chouffe, .pierrelles],
        ratings: previewRatings,
        kinds: levels([.beer, .red, .spirit, .white]),
        recommended: [
            .init(bottle: .chouffe, person: "Hugo", comment: "Légère et fruitée. Parfaite après le marché."),
            previewAdvice[0],
        ],
        yearAgo: [.init(bottle: .chouffe, date: aYearAgo(1), rating: 4, contacts: ["Hugo", "Léa"])],
        sections: [beerSection]
    )

    static let previewSpirits = WinesShowcase(
        figures: Figures(drinks: 79, tastings: 57, countries: 8, favorites: 12, wishes: 1),
        mainDrink: .spirit,
        gifts: [.oaked, .brut],
        ratings: previewRatings,
        kinds: levels([.spirit, .red, .beer, .sake, .white]),
        recommended: [.init(bottle: .lagavulin, person: "Camille", comment: "Pour un soir d’hiver, avec du chocolat noir.")],
        yearAgo: [
            .init(bottle: .oaked, date: aYearAgo(1), rating: 3, contacts: ["Paul"]),
            .init(bottle: .hune, date: aYearAgo(3), rating: 5, contacts: ["Marie"]),
        ],
        sections: [spiritSection]
    )

    static let previewEverything: WinesShowcase = {
        var showcase = preview
        showcase.figures = Figures(drinks: 12_480, tastings: 9_120, countries: 104, favorites: 1_320, wishes: 248)
        showcase.ratings = [
            .init(stars: 5, count: 820), .init(stars: 4, count: 4_210), .init(stars: 3, count: 2_600), .init(stars: 2, count: 310),
            .init(stars: 1, count: 12),
        ]
        showcase.goodPrice = 1_240
        showcase.gifts = [.brut, .chouffe]
        showcase.kinds = levels([.beer, .red, .spirit, .white, .rose, .sparkling, .sake, .sweet, .cider, .other])
        showcase.sections = [regionSection, beerSection, spiritSection]
        return showcase
    }()

    /// Too few ratings to rank anything.
    static let previewFew = WinesShowcase(
        figures: Figures(drinks: 3, tastings: 1, countries: 1, favorites: 1, wishes: 1),
        best: .drink(.charmes, stars: 5),
        kinds: [.red, .white, .sparkling].map { .init(kind: $0) },
        recommended: [previewAdvice[0]]
    )

    /// Every beer and spirit style, to check each landscape under its name.
    static let previewStyles = WinesShowcase(
        sections: [
            Section(drink: .beer, places: BeverageSubtype.allowed(for: .beer).map { .init(card: .style(.beer, $0), count: 4, average: 3.5) }),
            Section(drink: .spirit, places: BeverageSubtype.allowed(for: .spirit).map { .init(card: .style(.spirit, $0), count: 2) }),
        ]
    )

    private static let previewRatings: [RatingLevel] = [
        .init(stars: 5, count: 18), .init(stars: 4, count: 41), .init(stars: 3, count: 22), .init(stars: 2, count: 5),
    ]
    private static let previewBargains: [Bargain] = [
        .init(bottle: .chouffe, stars: 4), .init(bottle: .pierrelles, stars: 4),
        .init(bottle: .init(id: "ban", name: "Bandol Rosé", color: .rosé, producer: "Domaine Tempier", vintage: 2023, region: "Provence", country: "France", price: 32), stars: 4),
    ]
    private static let previewDomains: [Domain] = [
        .init(name: "Domaine Roulot", region: "Bourgogne", count: 4, average: 4.8, bottle: .charmes),
        .init(name: "Château Margaux", region: "Bordeaux", count: 3, average: 4.7, bottle: .pavillon),
        .init(name: "Trimbach", region: "Alsace", count: 5, average: 4.4, bottle: .hune),
    ]
    private static func levels(_ kinds: [Kind]) -> [KindLevel] {
        zip(kinds, [3.9, 4.1, 4, 3.6, 3.8, 3.4, 3.5, 3.7, nil, nil] as [Double?]).map { .init(kind: $0, average: $1) }
    }
    private static let previewAdvice: [Advice] = [
        .init(bottle: .mouches, person: "Marie", comment: "Le blanc du mariage de Léa. À goûter absolument."),
        .init(bottle: .brut, person: "Paul", comment: "Fin, jamais lourd. Mon champagne d’apéritif."),
        .init(bottle: .lagavulin, person: "Camille"),
    ]
    private static let regionSection = Section(
        drink: .wine,
        places: [
            .init(card: .region("Bourgogne"), count: 31, average: 4.3), .init(card: .region("Bordeaux"), count: 22, average: 3.9),
            .init(card: .country("Italie", code: "IT", vineyard: "it-chianti"), count: 14, average: 4),
            .init(card: .region("Rhône"), count: 12, average: 3.7), .init(card: .region("Alsace"), count: 8, average: 4.2),
            .init(card: .region("Provence"), count: 5, average: 3.4), .init(card: .abroad(vineyard: "es-rioja"), count: 4),
        ]
    )
    private static let beerSection = Section(
        drink: .beer,
        places: [.blonde, .ipa, .amber, .blanche, .stout, .triple].map { .init(card: .style(.beer, $0), count: 12, average: 3.5) }
    )
    private static let spiritSection = Section(
        drink: .spirit,
        places: [.whisky, .rum, .gin, .cognac, .tequila].map { .init(card: .style(.spirit, $0), count: 9, average: 3.8) }
    )

    private static func aYearAgo(_ days: Int) -> Date {
        let calendar = Calendar.current
        let lastYear = calendar.date(byAdding: .year, value: -1, to: .now) ?? .now
        return calendar.date(byAdding: .day, value: -days, to: lastYear) ?? .now
    }
}

extension WinesShowcase.Bottle {
    static let charmes = Self(id: "cha", name: "Les Charmes", color: .white, producer: "Domaine Roulot", vintage: 2020, appellation: "Meursault", region: "Bourgogne", country: "France", price: 189, labelFamily: .burgundy)
    static let mouches = Self(id: "mou", name: "Clos des Mouches", color: .white, producer: "Joseph Drouhin", vintage: 2019, appellation: "Beaune", region: "Bourgogne", country: "France", price: 115, labelFamily: .burgundy)
    static let brut = Self(id: "bru", name: "Brut Réserve", subtype: .sparkling, color: .white, producer: "Billecart-Salmon", appellation: "Champagne", region: "Champagne", country: "France", price: 52, labelFamily: .champagne)
    static let lagavulin = Self(id: "lag", name: "Lagavulin 16", beverageType: .spirit, subtype: .whisky, producer: "Lagavulin", country: "Écosse", labelFamily: .spirit)
    static let oaked = Self(id: "mak", name: "46 French Oaked", beverageType: .spirit, subtype: .whisky, producer: "Maker’s Mark", country: "États-Unis", labelFamily: .spirit)
    static let chouffe = Self(id: "cho", name: "La Chouffe", beverageType: .beer, subtype: .blonde, producer: "Brasserie d’Achouffe", country: "Belgique", price: 3)
    static let pavillon = Self(id: "pav", name: "Pavillon Rouge", color: .red, producer: "Château Margaux", vintage: 2015, appellation: "Margaux", region: "Bordeaux", country: "France", labelFamily: .chateau)
    static let hune = Self(id: "hun", name: "Clos Sainte Hune", color: .white, producer: "Trimbach", vintage: 2019, region: "Alsace", country: "France", labelFamily: .alsace)
    static let pierrelles = Self(id: "pie", name: "Les Pierrelles", color: .red, producer: "Domaine Belle", vintage: 2020, region: "Rhône", country: "France", price: 24, labelFamily: .rhone)
}
