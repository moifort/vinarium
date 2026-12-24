import Foundation

/// What the last tab opens on: every drink known, kept in a cellar or tasted elsewhere,
/// worked out from the lists the server already answers.
struct WinesShowcase: Codable, Equatable, Sendable {
    var figures = Figures()
    /// What is drunk the most: the landscape at the top and the first section follow it.
    var mainDrink: Drink = .wine
    /// The last two bottles received, the latest first.
    var gifts: [Bottle] = []
    /// How many drinks carry each number of stars, the best first; empty levels left out.
    var ratings: [RatingLevel] = []
    /// The kinds of drinks known, the most numerous first.
    var kinds: [Kind] = []
    var recommended: [Advice] = []
    /// What was opened around this day last year, the closest day first.
    var yearAgo: [Memory] = []
    var sections: [Section] = []

    struct Figures: Codable, Equatable, Sendable {
        /// The same wine drunk three times is one drink and three tastings.
        var drinks = 0
        var tastings = 0
        var countries = 0
        var favorites = 0
    }

    enum Drink: String, Codable, CaseIterable, Sendable {
        case wine, beer, spirit
    }

    /// Every beverage type and wine style falls into one of these.
    enum Kind: String, Codable, CaseIterable, Sendable, Identifiable {
        case red, white, rose, sparkling, sweet, beer, spirit, sake, cider, other
        var id: String { rawValue }
    }

    struct Section: Codable, Equatable, Sendable, Identifiable {
        let drink: Drink
        /// The most numerous first; what gathers the rest comes last.
        var cards: [Card]
        var id: Drink { drink }
    }

    enum Card: Codable, Hashable, Sendable {
        case region(String)
        /// A country and the landscape of the vineyard drunk the most there.
        case country(String, vineyard: String?)
        /// The countries too few to have their own card.
        case abroad(vineyard: String?)
        case style(BeverageType, BeverageSubtype)
    }

    struct RatingLevel: Codable, Equatable, Sendable {
        let stars: Int
        let count: Int
    }

    /// What it takes to draw a bottle and name it.
    struct Bottle: Codable, Equatable, Sendable, Identifiable {
        let id: String
        let name: String
        var beverageType: BeverageType = .wine
        var subtype: BeverageSubtype?
        var color: WineColor?
        var producer: String?
        var vintage: Int?
        var appellation: String?
        var region: String?
        var country: String?
        var labelFamily: BottleArtwork.LabelFamily?
        var labelTraits: BottleArtwork.LabelTraits?
    }

    struct Advice: Codable, Equatable, Sendable, Identifiable {
        let bottle: Bottle
        var person: String?
        var comment: String?
        var id: String { bottle.id }
    }

    struct Memory: Codable, Equatable, Sendable, Identifiable {
        let bottle: Bottle
        let date: Date
        var rating: Int?
        var contacts: [String] = []
        var id: String { bottle.id }
    }

    /// How far from the same day last year a tasting may be: on the very day alone,
    /// the shelf would stay empty most of the year.
    static let yearAgoMargin = 7
    static let railLimit = 10
    /// Below this, a drink other than the main one has no section.
    static let sectionMinimum = 10
    /// Below this, a foreign country joins the others.
    static let countryMinimum = 5
}

extension WinesShowcase {
    /// Drinks only recommended or wished for are known by hearsay: they count nowhere
    /// but on their own shelf.
    init(
        inCellar: [Wine] = [], tasted: [Wine] = [], favorites: [Wine] = [], gifted: [Wine] = [],
        recommended: [Wine] = [], today: Date = .now, calendar: Calendar = .autoupdatingCurrent
    ) {
        let known = Self.distinct(tasted + favorites + gifted + inCellar)
        figures = Figures(
            drinks: known.count,
            tastings: Set(tasted.map(\.id)).count,
            countries: Set(known.compactMap(Self.countryCode)).count,
            favorites: Self.distinct(favorites).count
        )
        let byDrink = Dictionary(grouping: known.filter { Drink($0.beverageType) != nil }) { Drink($0.beverageType)! }
        let drinks = Drink.allCases.sortedByCount { byDrink[$0]?.count ?? 0 }
        mainDrink = drinks[0]
        gifts = gifted.sorted { $0.createdAt > $1.createdAt }.prefix(2).map(Bottle.init)
        let rated = Self.distinct((tasted + favorites).filter { $0.rating != nil })
        ratings = Dictionary(grouping: rated.compactMap(\.rating).filter { (1...5).contains($0) }, by: \.self)
            .map { RatingLevel(stars: $0.key, count: $0.value.count) }
            .sorted { $0.stars > $1.stars }
        let byKind = Dictionary(grouping: known, by: Kind.init(_:))
        kinds = Kind.allCases.filter { byKind[$0] != nil }.sortedByCount { byKind[$0]?.count ?? 0 }
        self.recommended = recommended.sorted { $0.createdAt > $1.createdAt }.prefix(Self.railLimit).map {
            Advice(bottle: Bottle($0), person: $0.recommendedBy?.nonBlank, comment: $0.recommendationComment?.nonBlank)
        }
        yearAgo = Self.memories(of: tasted, today: today, calendar: calendar)
        sections = drinks.compactMap { drink in
            let wines = byDrink[drink] ?? []
            guard drink == drinks[0] || wines.count >= Self.sectionMinimum else { return nil }
            let cards = drink == .wine ? Self.places(of: wines) : Self.styles(of: wines)
            return cards.isEmpty ? nil : Section(drink: drink, cards: cards)
        }
    }

    /// One wine per label and vintage, however many bottles of it were drunk or kept.
    private static func distinct(_ wines: [Wine]) -> [Wine] {
        var seen: Set<[String]> = []
        return wines.filter { wine in
            seen.insert([
                wine.beverageType.rawValue, VineyardAtlas.folded(wine.domain ?? ""),
                VineyardAtlas.folded(wine.name), wine.vintage.map(String.init) ?? "",
            ]).inserted
        }
    }

    /// The atlas's code for a wine's country, or the country as written when it knows
    /// none; without a country, that of the vineyard it names.
    private static func countryCode(_ wine: Wine) -> String? {
        if let country = wine.country?.nonBlank {
            return VineyardAtlas.shipped?.countryCode(country) ?? VineyardAtlas.folded(country)
        }
        guard wine.beverageType == .wine else { return nil }
        return [wine.appellation, wine.region].lazy.compactMap { $0.flatMap { VineyardAtlas.shipped?.place($0) } }.first?.country
    }

    private static func memories(of tasted: [Wine], today: Date, calendar: Calendar) -> [Memory] {
        guard let lastYear = calendar.date(byAdding: .year, value: -1, to: calendar.startOfDay(for: today)) else { return [] }
        return tasted
            .compactMap { wine -> (distance: Int, memory: Memory)? in
                guard let date = wine.consumedDate,
                      let days = calendar.dateComponents([.day], from: lastYear, to: calendar.startOfDay(for: date)).day,
                      abs(days) <= yearAgoMargin
                else { return nil }
                return (abs(days), Memory(bottle: Bottle(wine), date: date, rating: wine.rating, contacts: wine.contacts ?? []))
            }
            .sorted { ($0.distance, $1.memory.date) < ($1.distance, $0.memory.date) }
            .prefix(railLimit)
            .map(\.memory)
    }

    /// The French regions and the countries drunk enough, then the rest of the world.
    private static func places(of wines: [Wine]) -> [Card] {
        var regions: [String: [Wine]] = [:], countries: [String: [Wine]] = [:]
        for wine in wines {
            guard let code = countryCode(wine) else { continue }
            if code != "FR" {
                countries[code, default: []].append(wine)
            } else if let region = wine.region?.nonBlank {
                regions[VineyardAtlas.folded(region), default: []].append(wine)
            }
        }
        let own = countries.filter { $0.value.count >= countryMinimum }
        let others = countries.filter { $0.value.count < countryMinimum }.values.flatMap(\.self)
        let named = regions.values.map { (card: Card.region($0[0].region?.nonBlank ?? ""), count: $0.count) }
            + own.map { code, wines in
                (card: Card.country(countryName(code) ?? wines[0].country ?? code, vineyard: vineyard(of: wines)), count: wines.count)
            }
        return named
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.card.name.localizedCompare($1.card.name) == .orderedAscending }
            .map(\.card)
            + (others.isEmpty ? [] : [.abroad(vineyard: vineyard(of: others))])
    }

    private static func countryName(_ code: String) -> String? {
        guard code.count == 2, let language = Bundle.main.preferredLocalizations.first else { return nil }
        return Locale(identifier: language).localizedString(forRegionCode: code)
    }

    /// The vineyard most of these wines come from, among those the atlas can show.
    private static func vineyard(of wines: [Wine]) -> String? {
        guard let atlas = VineyardAtlas.shipped else { return nil }
        let ids = wines
            .map { atlas.landscape(country: $0.country, appellation: $0.appellation, region: $0.region).id }
            .filter { $0 != atlas.neutral.id }
        let counts = Dictionary(grouping: ids, by: \.self).mapValues(\.count)
        return counts.keys.sorted().sortedByCount { counts[$0] ?? 0 }.first
    }

    /// The styles of these beers or spirits, the unknown ones gathered at the end.
    private static func styles(of wines: [Wine]) -> [Card] {
        guard let type = wines.first?.beverageType else { return [] }
        let allowed = BeverageSubtype.allowed(for: type)
        let counts = Dictionary(grouping: wines) { wine in
            wine.subtype.flatMap { allowed.contains($0) ? $0 : nil } ?? .other
        }.mapValues(\.count)
        let known = allowed.filter { $0 != .other && counts[$0] != nil }.sortedByCount { counts[$0] ?? 0 }
        return (known + (counts[.other] == nil ? [] : [.other])).map { .style(type, $0) }
    }
}

private extension Array {
    /// The most numerous first; equal ones keep their order.
    func sortedByCount(_ count: (Element) -> Int) -> [Element] {
        enumerated()
            .map { (offset: $0.offset, element: $0.element, count: count($0.element)) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.offset < $1.offset }
            .map(\.element)
    }
}

extension WinesShowcase.Drink {
    init?(_ type: BeverageType) {
        switch type {
        case .wine: self = .wine
        case .beer: self = .beer
        case .spirit: self = .spirit
        case .sake, .cider, .other: return nil
        }
    }
}

extension WinesShowcase.Kind {
    init(_ wine: Wine) {
        switch wine.beverageType {
        case .beer: self = .beer
        case .spirit: self = .spirit
        case .sake: self = .sake
        case .cider: self = .cider
        case .other: self = .other
        case .wine:
            switch (wine.subtype, wine.color) {
            case (.sparkling, _): self = .sparkling
            case (.sweet, _), (.lateHarvest, _), (.porto, _), (.fortified, _): self = .sweet
            case (.vinJaune, _), (_, .white): self = .white
            case (_, .red): self = .red
            case (_, .rosé): self = .rose
            case (_, nil): self = .other
            }
        }
    }

    var name: String {
        switch self {
        case .red: String(localized: "Rouge")
        case .white: String(localized: "Blanc")
        case .rose: String(localized: "Rosé")
        case .sparkling: String(localized: "Bulles")
        case .sweet: String(localized: "wines.sweet", defaultValue: "Doux")
        case .beer: String(localized: "Bières")
        case .spirit: String(localized: "wines.spirits", defaultValue: "Spiritueux")
        case .sake: String(localized: "Saké")
        case .cider: String(localized: "Cidre")
        case .other: String(localized: "Autres")
        }
    }
}

extension WinesShowcase.Card {
    var name: String {
        switch self {
        case let .region(name), let .country(name, _): name
        case .abroad: String(localized: "Étranger")
        case .style(_, .other): String(localized: "Autres")
        case let .style(type, subtype): subtype.label(for: type)
        }
    }

    var landscape: BeverageArtwork.Landscape? {
        switch self {
        case let .region(name):
            return VineyardAtlas.photo(beverageType: .wine, country: "FR", appellation: nil, region: name)
        case let .country(_, vineyard), let .abroad(vineyard):
            let atlas = VineyardAtlas.shipped
            return (atlas?.entries.first { $0.id == vineyard } ?? atlas?.neutral)?.photo
        case let .style(type, subtype):
            return VineyardAtlas.photo(beverageType: type, subtype: subtype, country: nil, appellation: nil, region: nil)
        }
    }
}

extension WinesShowcase.Bottle {
    init(_ wine: Wine) {
        self.init(
            id: wine.id, name: wine.name, beverageType: wine.beverageType, subtype: wine.subtype,
            color: wine.color, producer: wine.domain, vintage: wine.vintage, appellation: wine.appellation,
            region: wine.region, country: wine.country, labelFamily: wine.labelFamily, labelTraits: wine.labelTraits
        )
    }

    var style: BottleArtwork.Style {
        .of(id: id, beverageType: beverageType, subtype: subtype, color: color, family: labelFamily, traits: labelTraits, vintage: vintage)
    }

    var tint: WineTint { WineTint(beverageType: beverageType, subtype: subtype, color: color) }

    var landscape: BeverageArtwork.Landscape? {
        VineyardAtlas.photo(beverageType: beverageType, subtype: subtype, country: country, appellation: appellation, region: region)
    }
}

private extension String {
    var nonBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
