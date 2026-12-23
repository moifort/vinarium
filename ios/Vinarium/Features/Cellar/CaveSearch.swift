import Foundation

/// A label the cave's search holds in its field: a kind of drink, a moment to open it, a
/// row or a slot.
enum CaveSearchTag: Hashable, Sendable {
    case drink(Drink)
    case moment(Moment)
    /// A row of a cellar ("A"), or one of its slots ("A02").
    case place(row: String, col: Int?)

    /// Tags of one family add up, tags of different families narrow each other.
    enum Family: CaseIterable { case drink, moment, place }

    var family: Family {
        switch self {
        case .drink: .drink
        case .moment: .moment
        case .place: .place
        }
    }

    enum Drink: String, CaseIterable, Sendable {
        case red, white, rosé, sparkling
        /// Every strong drink together, its own kind known or not.
        case spirit
        case whisky, rum, gin, vodka, cognac, armagnac, tequila, liqueur, eauDeVie
        case beer, sake, cider
    }

    /// When a bottle is best opened, from the dates of its drinking window.
    enum Moment: String, CaseIterable, Sendable {
        case ready, soon, keep
    }
}

extension CaveSearchTag.Drink {
    /// The drink a bottle is found under: a sparkling wine whatever its colour, as on the
    /// rails of a cellar without slots. Nil when nothing says what it is.
    init?(type: BeverageType, subtype: BeverageSubtype?, color: WineColor?) {
        switch type {
        case .wine:
            if subtype == .sparkling {
                self = .sparkling
            } else {
                switch color {
                case .red: self = .red
                case .white: self = .white
                case .rosé: self = .rosé
                case nil: return nil
                }
            }
        case .spirit:
            self = switch subtype {
            case .whisky: .whisky
            case .rum: .rum
            case .gin: .gin
            case .vodka: .vodka
            case .cognac: .cognac
            case .armagnac: .armagnac
            case .tequila: .tequila
            case .liqueur: .liqueur
            case .eauDeVie: .eauDeVie
            default: .spirit
            }
        case .beer: self = .beer
        case .sake: self = .sake
        case .cider: self = .cider
        case .other: return nil
        }
    }

    var isStrong: Bool {
        switch self {
        case .spirit, .whisky, .rum, .gin, .vodka, .cognac, .armagnac, .tequila, .liqueur, .eauDeVie: true
        case .red, .white, .rosé, .sparkling, .beer, .sake, .cider: false
        }
    }

    func covers(_ drink: Self) -> Bool {
        self == drink || (self == .spirit && drink.isStrong)
    }

    var label: String {
        switch self {
        case .red: WineColor.red.label
        case .white: WineColor.white.label
        case .rosé: WineColor.rosé.label
        case .sparkling: BeverageSubtype.sparkling.label
        case .spirit: BeverageType.spirit.label
        case .whisky: BeverageSubtype.whisky.label
        case .rum: BeverageSubtype.rum.label
        case .gin: BeverageSubtype.gin.label
        case .vodka: BeverageSubtype.vodka.label
        case .cognac: BeverageSubtype.cognac.label
        case .armagnac: BeverageSubtype.armagnac.label
        case .tequila: BeverageSubtype.tequila.label
        case .liqueur: BeverageSubtype.liqueur.label
        case .eauDeVie: BeverageSubtype.eauDeVie.label
        case .beer: BeverageType.beer.label
        case .sake: BeverageType.sake.label
        case .cider: BeverageType.cider.label
        }
    }

    /// Names a drink goes by in every language ("champagne"), found from their first letters.
    fileprivate var styles: [String] {
        switch self {
        case .sparkling:
            ["champagne", "crémant", "effervescent", "mousseux", "bulles", "prosecco", "cava", "spumante", "frizzante", "sparkling"]
        case .whisky: ["whiskey", "bourbon", "scotch"]
        case .tequila: ["mezcal"]
        case .eauDeVie: ["grappa", "marc"]
        case .spirit: ["alcool"]
        default: []
        }
    }

    /// The same drink in the languages served, as the search over every wine knows them:
    /// found whole only, so "ros" does not bring the reds for "rosso".
    fileprivate var translations: [String] {
        switch self {
        case .red: ["rouge", "red", "rot", "rojo", "tinto", "rosso", "vermelho", "赤"]
        case .white: ["blanc", "white", "weiss", "weiß", "blanco", "bianco", "branco", "白"]
        case .rosé: ["rosé", "rosado", "rosato", "ロゼ"]
        case .sparkling: ["pétillant", "schaumwein", "sekt", "espumoso", "espumante", "シャンパン", "スパークリング"]
        case .spirit: ["spiritueux", "spirit", "spirits", "spirituosen", "destilado", "distillato", "蒸留酒"]
        case .whisky: ["whisky", "ウイスキー"]
        case .rum: ["rhum", "rum", "ron", "ラム"]
        case .gin: ["gin", "ジン"]
        case .vodka: ["vodka", "wodka", "ウォッカ"]
        case .cognac: ["cognac", "コニャック"]
        case .armagnac: ["armagnac"]
        case .tequila: ["tequila", "テキーラ"]
        case .liqueur: ["liqueur", "likör", "licor", "liquore", "リキュール"]
        case .eauDeVie: ["aguardiente", "acquavite", "obstbrand"]
        case .beer: ["bière", "beer", "bier", "cerveza", "birra", "cerveja", "ビール"]
        case .sake: ["saké", "日本酒", "酒"]
        case .cider: ["cidre", "cider", "apfelwein", "sidra", "sidro", "シードル"]
        }
    }
}

extension CaveSearchTag.Moment {
    /// One word, for the tag.
    var label: String {
        switch self {
        case .ready: String(localized: "Prêt")
        case .soon: String(localized: "Vite")
        case .keep: String(localized: "Garder")
        }
    }

    /// The whole phrase, for the menu and VoiceOver.
    var phrase: String {
        switch self {
        case .ready: String(localized: "Prêt à déguster")
        case .soon: String(localized: "À ouvrir bientôt")
        case .keep: String(localized: "À garder")
        }
    }

    /// The home's own rules; a bottle without dates is in no moment.
    func holds(from: Int?, until: Int?, year: Int) -> Bool {
        switch self {
        case .ready: (from != nil || until != nil) && (from ?? year) <= year && (until ?? year) >= year
        case .soon: until.map { $0 <= year + 1 } ?? false
        case .keep: from.map { $0 > year } ?? false
        }
    }

    fileprivate var styles: [String] {
        switch self {
        case .ready: ["boire", "drink", "trinken", "beber", "bere", "飲"]
        case .soon: ["boire", "urgent", "drink", "trinken", "beber", "bere", "飲"]
        case .keep: ["garde", "cellar", "lagern", "guardar", "conservare"]
        }
    }
}

extension CaveSearchTag {
    /// What VoiceOver and the menu read.
    var name: String {
        switch self {
        case let .drink(drink): drink.label
        case let .moment(moment): moment.phrase
        case let .place(row, nil): String(localized: "Rangée \(row)")
        case .place: String(localized: "Position \(position)")
        }
    }

    /// "A", or "A02" as the slot's own tag reads it.
    var position: String {
        guard case let .place(row, col) = self else { return "" }
        guard let col else { return row }
        return "\(row)\(col < 10 ? "0" : "")\(col)"
    }

    fileprivate func isMeant(by word: String) -> Bool {
        let (labels, styles, translations): ([String], [String], [String]) = switch self {
        case let .drink(drink): ([drink.label], drink.styles, drink.translations)
        case let .moment(moment): ([moment.label, moment.phrase], moment.styles, [])
        case .place: ([], [], [])
        }
        return CaveSearch.isMeant(by: word, starting: labels + styles, whole: translations)
    }
}

/// What a bottle is searched on, worked out once per wine.
struct CaveSearchFacts: Equatable, Sendable {
    let drink: CaveSearchTag.Drink?
    let drinkFrom: Int?
    let drinkUntil: Int?
    /// The wine's own words, folded.
    let text: String

    init(_ wine: Wine) {
        drink = .init(type: wine.beverageType, subtype: wine.subtype, color: wine.color)
        drinkFrom = wine.drinkFrom
        drinkUntil = wine.drinkUntil
        text = CaveSearch.fold(
            [wine.name, wine.domain, wine.appellation, wine.region, wine.vintage.map(String.init)]
                .compactMap(\.self).joined(separator: " ")
        )
    }
}

/// The cave's search: its tags, and what is being typed after them. It is answered from the
/// bottles already loaded, without asking the server.
struct CaveSearch: Equatable, Sendable {
    private(set) var tags: [CaveSearchTag] = []
    var text = ""

    init(tags: [CaveSearchTag] = [], text: String = "") {
        self.tags = tags
        self.text = text
    }

    var isActive: Bool { !tags.isEmpty || !typed.isEmpty }

    private var typed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: Editing

    /// A tag takes the place of the text it was typed or picked from.
    mutating func add(_ tag: CaveSearchTag) {
        tags = Self.adding(tag, to: tags)
        text = ""
    }

    mutating func remove(_ tag: CaveSearchTag) {
        tags.removeAll { $0 == tag }
    }

    mutating func replace(_ tag: CaveSearchTag, with other: CaveSearchTag) {
        guard let index = tags.firstIndex(of: tag) else { return }
        tags[index] = other
        var seen = Set<CaveSearchTag>()
        tags = tags.filter { seen.insert($0).inserted }
    }

    /// A slot typed in full ("a2", "A 02") becomes its tag; a word never does by itself.
    mutating func commitPlace(rows: Int) -> Bool {
        guard case let .slot(tag)? = typedPlace(rows: rows) else { return false }
        add(tag)
        return true
    }

    /// A slot narrows its row, a row widens its slots.
    private static func adding(_ tag: CaveSearchTag, to tags: [CaveSearchTag]) -> [CaveSearchTag] {
        guard !tags.contains(tag) else { return tags }
        let kept = tags.filter { other in
            guard case let .place(row, col) = tag, case let .place(otherRow, otherCol) = other, row == otherRow
            else { return true }
            return col != nil && otherCol != nil
        }
        return kept + [tag]
    }

    // MARK: Reading the text

    private enum TypedPlace {
        /// "a", "a0": which row, not yet which slot.
        case row(String, digits: String)
        case slot(CaveSearchTag)
    }

    /// The text as a row or a slot of the cellars shown, which have up to `rows` rows.
    private func typedPlace(rows: Int) -> TypedPlace? {
        guard let match = typed.wholeMatch(of: /([A-Za-z])[\s\-]?(\d{0,3})/) else { return nil }
        let row = match.1.uppercased()
        guard let letter = row.unicodeScalars.first, Int(letter.value) - 65 < rows else { return nil }
        guard let col = Int(match.2), col > 0 else { return .row(row, digits: String(match.2)) }
        return .slot(.place(row: row, col: col))
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    }

    private static func words(_ text: String) -> [String] {
        fold(text).split(whereSeparator: \.isWhitespace).map(String.init)
    }

    fileprivate static func isMeant(by word: String, starting: [String], whole: [String]) -> Bool {
        starting.contains { words($0).contains { $0.hasPrefix(word) } } || whole.contains { fold($0) == word }
    }
}

// MARK: - Answering

extension CaveSearch {
    /// What the bottles are held against: the tags, the slot being typed among them, and the
    /// words left.
    struct Filter: Equatable {
        let tags: [CaveSearchTag]
        let words: [String]
        private let drinks: [CaveSearchTag.Drink]
        private let moments: [CaveSearchTag.Moment]
        private let places: [(row: String, col: Int?)]
        /// The drinks each word names: "bulles" finds the sparkling wines too.
        private let drinksMeant: [[CaveSearchTag.Drink]]

        init(tags: [CaveSearchTag], words: [String] = []) {
            self.tags = tags
            self.words = words
            drinks = tags.compactMap { if case let .drink(drink) = $0 { drink } else { nil } }
            moments = tags.compactMap { if case let .moment(moment) = $0 { moment } else { nil } }
            places = tags.compactMap { if case let .place(row, col) = $0 { (row, col) } else { nil } }
            drinksMeant = words.map { word in
                CaveSearchTag.Drink.allCases.filter { CaveSearchTag.drink($0).isMeant(by: word) }
            }
        }

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.tags == rhs.tags && lhs.words == rhs.words }

        /// The only slot asked for, which shows even when it is free.
        var onlySlot: (row: String, col: Int)? {
            guard words.isEmpty, tags.count == 1, case let .place(row, col?) = tags[0] else { return nil }
            return (row, col)
        }

        func holds(_ facts: CaveSearchFacts, year: Int) -> Bool {
            (drinks.isEmpty || drinks.contains { drink in facts.drink.map(drink.covers) ?? false })
                && (moments.isEmpty || moments.contains {
                    $0.holds(from: facts.drinkFrom, until: facts.drinkUntil, year: year)
                })
        }

        /// A bottle without a slot stands in no row.
        func holds(_ slot: CuveeSlot) -> Bool {
            places.isEmpty || (slot.hasSlot && places.contains { place in
                place.row == slot.rowLabel && (place.col == nil || place.col == slot.colLabel)
            })
        }

        /// Every word is found in the wine, its drink or its cellar's name.
        func holdsWords(_ facts: CaveSearchFacts, cellarName: String) -> Bool {
            zip(words, drinksMeant).allSatisfy { word, drinks in
                facts.text.contains(word) || cellarName.contains(word)
                    || drinks.contains { drink in facts.drink.map(drink.covers) ?? false }
            }
        }
    }

    /// Nil when nothing narrows the cave yet: no tag, no text, or a row's letter alone.
    func filter(rows: Int) -> Filter? {
        var tags = tags
        var words: [String] = []
        switch typedPlace(rows: rows) {
        case let .slot(tag): tags = Self.adding(tag, to: tags)
        case let .row(row, digits) where !digits.isEmpty: tags = Self.adding(.place(row: row, col: nil), to: tags)
        case .row: break
        case nil: words = Self.words(typed)
        }
        return tags.isEmpty && words.isEmpty ? nil : Filter(tags: tags, words: words)
    }

    /// The tags to pick from.
    struct Offer: Equatable {
        /// One line per family.
        var lines: [[CaveSearchTag]] = []
        /// What each tag of the field can be changed for, itself included.
        var alternatives: [CaveSearchTag: [CaveSearchTag]] = [:]
    }

    /// Only tags that find something: one of another family must narrow what is found, one
    /// of the same family widens it.
    func offer(
        for items: [(facts: CaveSearchFacts, slots: [CuveeSlot])], rows: Int, namesRows: Bool, year: Int
    ) -> Offer {
        func count(_ tags: [CaveSearchTag]) -> Int {
            let filter = Filter(tags: tags)
            return items.reduce(0) { total, item in
                filter.holds(item.facts, year: year) ? total + item.slots.count { filter.holds($0) } : total
            }
        }
        let found = count(tags)
        func narrows(_ tag: CaveSearchTag) -> Bool {
            guard !tags.contains(tag) else { return false }
            let gain = count(tags.filter { $0.family != tag.family } + [tag])
            // What is being typed is meant: it only has to find something.
            guard gain > 0, !tags.isEmpty, typed.isEmpty else { return gain > 0 }
            let siblings = tags.filter { $0.family == tag.family }
            guard !siblings.isEmpty else { return gain < found }
            guard case let .place(row, _) = tag else { return true }
            return !siblings.contains { if case .place(row, _) = $0 { true } else { false } }
        }

        // "Spiritueux" gathers several kinds; alone, a kind says it better.
        let strong = Set(items.compactMap(\.facts.drink).filter(\.isStrong))
        let gathers = strong.count > 1 || strong.contains(.spirit)
        let drinks = CaveSearchTag.Drink.allCases
            .filter { $0 != .spirit || gathers }
            .map(CaveSearchTag.drink)
        let moments = CaveSearchTag.Moment.allCases.map(CaveSearchTag.moment)
        let letters = (0..<rows).map { String(UnicodeScalar(UInt8(65 + $0))) }
        let rowTags = letters.map { CaveSearchTag.place(row: $0, col: nil) }

        let lines: [[CaveSearchTag]]
        switch typedPlace(rows: rows) {
        case let .row(row, digits):
            lines = [(digits.isEmpty ? [.place(row: row, col: nil)] : []) + slots(of: row, startingWith: digits, in: items)]
        case let .slot(.place(row, col?)):
            lines = [slots(of: row, startingWith: String(col), in: items)]
        case .slot, nil:
            if typed.isEmpty {
                lines = [drinks, moments, namesRows ? rowTags : []]
            } else if let word = Self.words(typed).last, word.count > 1 || !word.allSatisfy(\.isASCII) {
                lines = [(drinks + moments).filter { $0.isMeant(by: word) }]
            } else {
                lines = []
            }
        }

        var alternatives: [CaveSearchTag: [CaveSearchTag]] = [:]
        for tag in tags {
            let family: [CaveSearchTag] = switch tag {
            case .drink: drinks
            case .moment: moments
            case .place: rowTags
            }
            let others = tags.filter { $0.family != tag.family }
            alternatives[tag] = family.filter { $0 == tag || (!tags.contains($0) && count(others + [$0]) > 0) }
        }
        return Offer(lines: lines.map { $0.filter(narrows) }.filter { !$0.isEmpty }, alternatives: alternatives)
    }

    /// The filled slots of a row whose number starts as typed, "0" or not.
    private func slots(
        of row: String, startingWith digits: String, in items: [(facts: CaveSearchFacts, slots: [CuveeSlot])]
    ) -> [CaveSearchTag] {
        let number = String(digits.drop { $0 == "0" })
        let cols = Set(items.flatMap(\.slots).filter { $0.hasSlot && $0.rowLabel == row }.map(\.colLabel))
        return cols.sorted()
            .filter { col in
                let padded = col < 10 ? "0\(col)" : "\(col)"
                return padded.hasPrefix(digits) || (!number.isEmpty && "\(col)".hasPrefix(number))
            }
            .map { .place(row: row, col: $0) }
    }
}
