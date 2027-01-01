import Foundation

/// What the last tab opens on: every drink known, kept in a cellar or tasted elsewhere,
/// worked out from the lists the server already answers.
struct WinesShowcase: Codable, Equatable, Sendable {
    var figures = Figures()
    /// What is drunk the most: the landscape at the top and the first section follow it.
    var mainDrink: Drink = .wine
    /// What the page opens on: the region rated best, or the drink rated best while too
    /// few are rated to rank regions. Nil as long as nothing is rated.
    var best: Best?
    /// The last two bottles received, the latest first.
    var gifts: [Bottle] = []
    /// How many drinks carry each number of stars, the best first; empty levels left out,
    /// and empty until enough drinks are rated to compare them.
    var ratings: [RatingLevel] = []
    /// What a drink rated 4 or 5 costs on average, in euros.
    var goodPrice: Double?
    /// The drinks rated 4 or 5 that cost no more than that, the cheapest first.
    var bargains: [Bargain] = []
    /// The producers rated best.
    var domains: [Domain] = []
    /// The kinds of drinks known, the most numerous first.
    var kinds: [KindLevel] = []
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
        var wishes = 0
    }

    /// Nothing known yet, not even by hearsay.
    var isEmpty: Bool { figures.drinks == 0 && figures.wishes == 0 }

    enum Best: Codable, Equatable, Sendable {
        case place(Place, bottle: Bottle)
        case drink(Bottle, stars: Int)
    }

    struct Place: Codable, Equatable, Sendable, Identifiable {
        let card: Card
        let count: Int
        /// Nil below `rankingMinimum` ratings: one star would speak for a whole region.
        var average: Double?
        var id: Card { card }
    }

    struct KindLevel: Codable, Equatable, Sendable, Identifiable {
        let kind: Kind
        var average: Double?
        var id: Kind { kind }
    }

    struct Bargain: Codable, Equatable, Sendable, Identifiable {
        let bottle: Bottle
        let stars: Int
        var id: String { bottle.id }
    }

    struct Domain: Codable, Equatable, Sendable, Identifiable {
        let name: String
        var region: String?
        let count: Int
        let average: Double
        let bottle: Bottle
        var id: String { name }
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
        var places: [Place]
        var id: Drink { drink }
    }

    enum Card: Codable, Hashable, Sendable {
        case region(String)
        /// A country by its code, and the landscape of the vineyard drunk the most there.
        case country(String, code: String, vineyard: String?)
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
        /// In euros.
        var price: Double?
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
    /// Below this many rated drinks, neither how they spread nor what they cost says much.
    static let ratingsMinimum = 5
    /// Below this many ratings, a region, a producer or a kind has no average and no rank.
    static let rankingMinimum = 3
    static let domainLimit = 3
}

extension WinesShowcase {
    /// Drinks only recommended or wished for are known by hearsay: they count nowhere
    /// but on their own shelf.
    init(
        inCellar: [Wine] = [], tasted: [Wine] = [], favorites: [Wine] = [], gifted: [Wine] = [],
        recommended: [Wine] = [], today: Date = .now, calendar: Calendar = .autoupdatingCurrent
    ) {
        let known = Self.known(inCellar: inCellar, tasted: tasted, favorites: favorites, gifted: gifted)
        figures = Figures(
            drinks: known.count,
            tastings: Set(tasted.map(\.id)).count,
            countries: Set(known.compactMap(Self.countryCode)).count,
            favorites: Self.distinct(favorites).count,
            wishes: Self.distinct(recommended).count
        )
        let byDrink = Dictionary(grouping: known.filter { Drink($0.beverageType) != nil }) { Drink($0.beverageType)! }
        let drinks = Drink.allCases.sortedByCount { byDrink[$0]?.count ?? 0 }
        mainDrink = drinks[0]
        gifts = gifted.sorted { $0.createdAt > $1.createdAt }.prefix(2).map(Bottle.init)
        let ranked = known.filter { Self.stars($0) != nil }.sortedByRating()
        if ranked.count >= Self.ratingsMinimum {
            ratings = Dictionary(grouping: ranked.compactMap(Self.stars), by: \.self)
                .map { RatingLevel(stars: $0.key, count: $0.value.count) }
                .sorted { $0.stars > $1.stars }
            let priced = ranked.filter { (Self.stars($0) ?? 0) >= 4 && Self.price($0) != nil }
            if priced.count >= Self.rankingMinimum {
                let average = priced.compactMap(Self.price).reduce(0, +) / Double(priced.count)
                goodPrice = average
                bargains = priced.filter { (Self.price($0) ?? 0) <= average }
                    .sorted { (Self.price($0) ?? 0) < (Self.price($1) ?? 0) }
                    .prefix(Self.railLimit)
                    .map { Bargain(bottle: Bottle($0), stars: Self.stars($0) ?? 0) }
            }
        }
        domains = Self.domains(of: known)
        let byKind = Dictionary(grouping: known, by: Kind.init(_:))
        kinds = Kind.allCases.filter { byKind[$0] != nil }.sortedByCount { byKind[$0]?.count ?? 0 }
            .map { kind in KindLevel(kind: kind, average: Self.average(of: byKind[kind] ?? [])) }
        self.recommended = recommended.sorted { $0.createdAt > $1.createdAt }.prefix(Self.railLimit).map {
            Advice(bottle: Bottle($0), person: $0.recommendedBy?.nonBlank, comment: $0.recommendationComment?.nonBlank)
        }
        yearAgo = Self.memories(of: tasted, today: today, calendar: calendar)
        let regions = Self.places(of: byDrink[.wine] ?? [])
        sections = drinks.compactMap { drink in
            let wines = byDrink[drink] ?? []
            guard drink == drinks[0] || wines.count >= Self.sectionMinimum else { return nil }
            let groups = drink == .wine ? regions : Self.styles(of: wines)
            let places = groups.map { Place(card: $0.card, count: $0.wines.count, average: Self.average(of: $0.wines)) }
            return places.isEmpty ? nil : Section(drink: drink, places: places)
        }
        best = Self.best(among: regions) ?? ranked.first.map { .drink(Bottle($0), stars: $0.rating ?? 0) }
    }

    /// Everything kept in a cellar, drunk, loved or received, each drink once. The tasted
    /// ones come first: theirs is the copy that carries the stars.
    static func known(inCellar: [Wine], tasted: [Wine], favorites: [Wine], gifted: [Wine]) -> [Wine] {
        let all = tasted + favorites + gifted + inCellar
        return distinct(all.filter { stars($0) != nil } + all)
    }

    /// The drinks a card counts, so the list it opens holds exactly those.
    static func wines(_ wines: [Wine], in card: Card) -> [Wine] {
        switch card {
        case let .region(name):
            let region = VineyardAtlas.folded(name)
            return wines.filter {
                $0.beverageType == .wine && countryCode($0) == "FR" && VineyardAtlas.folded($0.region ?? "") == region
            }
        case let .country(_, code, _):
            return wines.filter { $0.beverageType == .wine && countryCode($0) == code }
        case .abroad:
            let foreign = wines.filter { $0.beverageType == .wine }.map { (wine: $0, code: countryCode($0)) }
            let counts = Dictionary(grouping: foreign.compactMap(\.code), by: \.self).mapValues(\.count)
            return foreign.filter { $0.code != nil && $0.code != "FR" && (counts[$0.code ?? ""] ?? 0) < countryMinimum }.map(\.wine)
        case let .style(type, subtype):
            return wines.filter { $0.beverageType == type && style(of: $0) == subtype }
        }
    }

    /// The wines of one producer, however its name is written.
    static func wines(_ wines: [Wine], from domain: String) -> [Wine] {
        let name = VineyardAtlas.folded(domain)
        return wines.filter { $0.beverageType == .wine && VineyardAtlas.folded($0.domain ?? "") == name }
    }

    private static func stars(_ wine: Wine) -> Int? {
        wine.rating.flatMap { (1...5).contains($0) ? $0 : nil }
    }

    private static func price(_ wine: Wine) -> Double? {
        wine.purchasePrice.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }

    private static func average(of rated: [Wine]) -> Double? {
        let stars = rated.compactMap(stars)
        return stars.count >= rankingMinimum ? Double(stars.reduce(0, +)) / Double(stars.count) : nil
    }

    /// The groups come the most numerous first, which settles equal averages.
    private static func best(among groups: [Group]) -> Best? {
        var best: (average: Double, group: Group)?
        for group in groups {
            if case .abroad = group.card { continue }
            guard let average = average(of: group.wines), average > best?.average ?? 0 else { continue }
            best = (average, group)
        }
        guard let best, let bottle = best.group.wines.filter({ stars($0) != nil }).sortedByRating().first else { return nil }
        let place = Place(card: best.group.card, count: best.group.wines.count, average: best.average)
        return .place(place, bottle: Bottle(bottle))
    }

    private static func domains(of known: [Wine]) -> [Domain] {
        let houses = Dictionary(grouping: known.filter { $0.beverageType == .wine && $0.domain?.nonBlank != nil }) {
            VineyardAtlas.folded($0.domain ?? "")
        }
        return houses.values.compactMap { wines -> Domain? in
            guard let average = average(of: wines), let first = wines.filter({ stars($0) != nil }).sortedByRating().first,
                  let name = first.domain?.nonBlank
            else { return nil }
            let regions = Dictionary(grouping: wines.compactMap { $0.region?.nonBlank }, by: \.self).mapValues(\.count)
            return Domain(
                name: name, region: regions.keys.sorted().sortedByCount { regions[$0] ?? 0 }.first,
                count: wines.count, average: average, bottle: Bottle(first)
            )
        }
        .sorted {
            if $0.average != $1.average { return $0.average > $1.average }
            return $0.count != $1.count ? $0.count > $1.count : $0.name.localizedCompare($1.name) == .orderedAscending
        }
        .prefix(domainLimit)
        .map(\.self)
    }

    private static func style(of wine: Wine) -> BeverageSubtype {
        let allowed = BeverageSubtype.allowed(for: wine.beverageType)
        return wine.subtype.flatMap { allowed.contains($0) ? $0 : nil } ?? .other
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

    /// A card and the drinks behind it.
    private typealias Group = (card: Card, wines: [Wine])

    /// The French regions and the countries drunk enough, then the rest of the world.
    private static func places(of wines: [Wine]) -> [Group] {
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
        let named: [Group] = regions.values.map { (.region($0[0].region?.nonBlank ?? ""), $0) }
            + own.map { code, wines in
                (.country(countryName(code) ?? wines[0].country ?? code, code: code, vineyard: vineyard(of: wines)), wines)
            }
        return named
            .sorted { $0.wines.count != $1.wines.count ? $0.wines.count > $1.wines.count : $0.card.name.localizedCompare($1.card.name) == .orderedAscending }
            + (others.isEmpty ? [] : [(.abroad(vineyard: vineyard(of: others)), others)])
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
    private static func styles(of wines: [Wine]) -> [Group] {
        guard let type = wines.first?.beverageType else { return [] }
        let groups = Dictionary(grouping: wines, by: style(of:))
        let known = BeverageSubtype.allowed(for: type).filter { $0 != .other && groups[$0] != nil }
            .sortedByCount { groups[$0]?.count ?? 0 }
        return (known + (groups[.other] == nil ? [] : [.other])).map { (.style(type, $0), groups[$0] ?? []) }
    }
}

private extension [Wine] {
    /// The most stars first, then the loved ones, then the latest.
    func sortedByRating() -> [Wine] {
        sorted { left, right in
            let stars = (left.rating ?? 0, right.rating ?? 0)
            if stars.0 != stars.1 { return stars.0 > stars.1 }
            if left.isFavorite != right.isFavorite { return left.isFavorite }
            return left.updatedAt != right.updatedAt ? left.updatedAt > right.updatedAt : left.id < right.id
        }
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

    /// The pills of the list, always the same ones.
    static let pills: [Self] = [.red, .white, .rose, .sparkling, .beer, .spirit]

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
        case let .region(name), let .country(name, _, _): name
        case .abroad: String(localized: "Étranger")
        case .style(_, .other): String(localized: "Autres")
        case let .style(type, subtype): subtype.label(for: type)
        }
    }

    var landscape: BeverageArtwork.Landscape? {
        switch self {
        case let .region(name):
            return VineyardAtlas.photo(beverageType: .wine, country: "FR", appellation: nil, region: name)
        case let .country(_, _, vineyard), let .abroad(vineyard):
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
            region: wine.region, country: wine.country, price: wine.purchasePrice, labelFamily: wine.labelFamily, labelTraits: wine.labelTraits
        )
    }

    var style: BottleArtwork.Style {
        .of(id: id, beverageType: beverageType, subtype: subtype, color: color, family: labelFamily, traits: labelTraits, vintage: vintage)
    }

    var tint: WineTint { WineTint(beverageType: beverageType, subtype: subtype, color: color) }

    /// What a card draws of it.
    var artwork: HomeWineList.Item {
        .init(
            id: id, wineId: id, beverageType: beverageType, subtype: subtype, color: color, producer: producer,
            name: name, vintage: vintage, labelFamily: labelFamily, labelTraits: labelTraits, appellation: appellation
        )
    }

    /// "2019 · Joseph Drouhin".
    var subtitle: String? {
        let parts = [vintage.map { String($0) }, producer?.nonBlank].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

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
