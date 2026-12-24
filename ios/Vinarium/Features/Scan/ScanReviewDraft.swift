import Foundation

/// Everything the review page holds between the scan and the save, as typed: the
/// bottle's facts, then what was said of it. One value, so the page, the sheet that
/// corrects a few facts and the web enrichment all work on the same thing.
struct ScanReviewDraft: Equatable {
    /// One fact of the bottle, as the page asks for it to be corrected.
    enum Field: CaseIterable, Hashable {
        case name, beverageType, color, subtype, producer, cuvee, vintage
        case appellation, region, country, classification
        case grapes, alcohol, price
        case drinkFrom, drinkUntil

        private var isWineOnly: Bool {
            switch self {
            case .color, .cuvee, .appellation, .classification, .grapes, .drinkFrom, .drinkUntil: true
            default: false
            }
        }

        func applies(to type: BeverageType) -> Bool {
            self == .price ? type.showsPrice : type == .wine || !isWineOnly
        }
    }

    var name: String
    var beverageType: BeverageType { didSet { dropForeignSubtype() } }
    var color: WineColor
    var subtype: BeverageSubtype?
    var producer: String
    var cuvee: String
    var vintage: String
    var appellation: String
    var region: String
    var country: String
    var classification: String
    var grapes: String
    var alcohol: String
    /// Typed and shown in the display currency.
    var price: String
    var drinkFrom: String
    var drinkUntil: String

    /// A wine case rather than a bottle.
    let isCase: Bool
    /// The bottles to add: one, or those of the case; nil until the reader says how many.
    var bottles: Int?

    var favorite = false
    var rating = 0
    var tastingDate = Date()
    var company: [TastingCompanion] = []
    var tastingNotes = ""
    var location: TastingLocationDraft?
    var giver: TastingCompanion?
    var recommender: TastingCompanion?
    var recommendationComment = ""

    init(_ scan: ScanResult, location: TastingLocationDraft? = nil) {
        name = scan.name
        beverageType = scan.beverageType
        color = scan.color ?? .red
        subtype = scan.subtype
        producer = scan.domain ?? ""
        cuvee = scan.cuvee ?? ""
        vintage = scan.vintage.map(String.init) ?? ""
        appellation = scan.appellation ?? ""
        region = scan.region ?? ""
        country = scan.country ?? ""
        classification = scan.classification ?? ""
        grapes = scan.grapeVarieties.joined(separator: ", ")
        alcohol = scan.alcoholContent.map(Self.alcoholText) ?? ""
        price = scan.estimatedPrice.map(Money.editableTextFromEur) ?? ""
        drinkFrom = scan.drinkFrom.map(String.init) ?? ""
        drinkUntil = scan.drinkUntil.map(String.init) ?? ""
        isCase = scan.isCase
        bottles = scan.isCase ? scan.caseSize : 1
        self.location = location
        // A subtype the picker does not know would make its selection silently empty.
        dropForeignSubtype()
    }

    var isWine: Bool { beverageType == .wine }

    /// Whether a tasting was started: its date only matters, and shows, from then on.
    var hasTasting: Bool {
        rating > 0 || favorite || !company.isEmpty || !tastingNotes.isEmpty
            || !Calendar.current.isDateInToday(tastingDate)
    }

    private static func alcoholText(_ value: Double) -> String { String(format: "%.1f", value) }

    private mutating func dropForeignSubtype() {
        if let subtype, !BeverageSubtype.allowed(for: beverageType).contains(subtype) {
            self.subtype = nil
        }
    }
}

// MARK: - What arrives after the page opened

extension ScanReviewDraft {
    /// The same reading completed by the web search. What the label itself said of the
    /// producer, the cuvée, the alcohol and the price stands.
    func enriched(by web: BeverageEnrichment) -> Self {
        var next = self
        func text(_ path: WritableKeyPath<Self, String>, _ value: String?, onlyIfEmpty: Bool = false) {
            guard let value, !value.isEmpty, !onlyIfEmpty || self[keyPath: path].isEmpty else { return }
            next[keyPath: path] = value
        }
        text(\.producer, web.domain, onlyIfEmpty: true)
        text(\.cuvee, web.cuvee, onlyIfEmpty: true)
        text(\.alcohol, web.alcoholContent.map(Self.alcoholText), onlyIfEmpty: true)
        text(\.price, web.estimatedPrice.map(Money.editableTextFromEur), onlyIfEmpty: true)
        text(\.appellation, web.appellation)
        text(\.region, web.region)
        text(\.country, web.country)
        text(\.classification, web.classification)
        text(\.grapes, web.grapeVarieties.joined(separator: ", "))
        text(\.drinkFrom, web.drinkFrom.map(String.init))
        text(\.drinkUntil, web.drinkUntil.map(String.init))
        next.subtype = web.subtype ?? subtype
        next.dropForeignSubtype()
        return next
    }

    /// Follows a reading that changed under the user's hands: every value still as `old`
    /// had it takes the one of `new`, every value the user changed stays theirs.
    mutating func rebase(from old: Self, onto new: Self) {
        func carry<Value: Equatable>(_ path: WritableKeyPath<Self, Value>) {
            if self[keyPath: path] == old[keyPath: path] { self[keyPath: path] = new[keyPath: path] }
        }
        carry(\.producer)
        carry(\.cuvee)
        carry(\.alcohol)
        carry(\.price)
        carry(\.appellation)
        carry(\.region)
        carry(\.country)
        carry(\.classification)
        carry(\.grapes)
        carry(\.drinkFrom)
        carry(\.drinkUntil)
        carry(\.subtype)
        carry(\.location)
        dropForeignSubtype()
    }
}

// MARK: - What is drawn

extension ScanReviewDraft {
    /// What the bottle, its label and its landscape are drawn from.
    func preview(traits: BottleArtwork.LabelTraits?) -> WineSheetPreview {
        func known(_ text: String) -> String? { text.isEmpty ? nil : text }
        return WineSheetPreview(
            // The bottle has no id yet: a steady one keeps its glass and label from
            // changing while its facts are corrected.
            id: "scan",
            name: name,
            beverageType: beverageType,
            subtype: subtype,
            color: isWine ? color : nil,
            producer: known(producer),
            vintage: Int(vintage),
            appellation: isWine ? known(appellation) : nil,
            region: known(region),
            country: known(country),
            classification: isWine ? known(classification) : nil,
            labelTraits: traits
        )
    }

    /// "Rouge · Languedoc · France".
    var origin: String {
        let kind = isWine ? subtype?.label(for: .wine) ?? color.label : beverageType.kindLabel(subtype)
        return [kind, region, country].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// "2016 · Pays d'Hérault", under the name while the bottles are placed.
    private var placeDetails: String {
        let known = [vintage, appellation.isEmpty ? region : appellation].filter { !$0.isEmpty }
        return known.isEmpty ? origin : known.joined(separator: " · ")
    }

    /// "13,5 %" in French, "13 %" for a round degree.
    var alcoholLabel: String? {
        Money.number(alcohol).map { "\($0.formatted(.number.precision(.fractionLength(0...1)))) %" }
    }

    var priceLabel: String? {
        Money.number(price).map { Money.glued(Money.toEur($0)) }
    }

    /// "2023 à 2036", or the one end that is known.
    var windowLabel: String? {
        switch (drinkFrom.isEmpty, drinkUntil.isEmpty) {
        case (false, false): String(localized: "\(drinkFrom) à \(drinkUntil)")
        case (false, true): String(localized: "Dès \(drinkFrom)")
        case (true, false): String(localized: "Jusqu'en \(drinkUntil)")
        case (true, true): nil
        }
    }
}

// MARK: - What is saved

extension ScanReviewDraft {
    func submission(_ choice: ScanDestination, traits: BottleArtwork.LabelTraits?) -> ScanSubmission {
        ScanSubmission(
            request: request(traits: traits),
            peoplePhotos: WineContactPhotos(giver: giver, recommender: recommender)
                .matching(giver: giver?.name, recommender: recommender?.name),
            choice: choice,
            bottles: bottles ?? 1,
            look: preview(traits: traits),
            details: placeDetails,
            favorite: favorite,
            rating: rating,
            tastingDate: tastingDate,
            contacts: company,
            tastingNotes: Self.filled(tastingNotes),
            recommenderName: recommender?.name,
            recommendationComment: Self.filled(recommendationComment)
        )
    }

    private func request(traits: BottleArtwork.LabelTraits?) -> CreateWineRequest {
        let varieties = grapes
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return CreateWineRequest(
            name: name,
            beverageType: beverageType,
            color: isWine ? color : nil,
            subtype: subtype,
            domain: Self.filled(producer),
            vintage: Int(vintage),
            appellation: isWine ? Self.filled(appellation) : nil,
            cuvee: isWine ? Self.filled(cuvee) : nil,
            region: Self.filled(region),
            country: Self.filled(country),
            grapeVarieties: isWine && !varieties.isEmpty ? varieties : nil,
            alcoholContent: Money.number(alcohol),
            classification: isWine ? Self.filled(classification) : nil,
            // Shown and typed in the display currency; store euros.
            purchasePrice: Money.number(price).map(Money.toEur),
            drinkFrom: isWine ? Int(drinkFrom) : nil,
            drinkUntil: isWine ? Int(drinkUntil) : nil,
            giftedBy: giver?.name,
            latitude: location?.latitude,
            longitude: location?.longitude,
            placeName: location?.placeName,
            labelTraits: traits
        )
    }

    private static func filled(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
