import Foundation

/// The photographs of vineyards shipped with the app, one per wine region, and the
/// rule that picks one for a wine from what it says of its origin. The home and the
/// wine's sheet ask the same question with the same fields, so a wine stands in the
/// same landscape on both. Nothing is fetched: the pictures and their catalogue are in
/// the app.
///
/// The appellation is read first, then the region; each by its whole name, then
/// without the mentions a label adds ("AOC", "DOCG", "Grand Cru"…), then by the most
/// specific place it names ("Rioja Reserva" is the Rioja, "Porto-Vecchio" is Corsica,
/// not the Douro). The country, when given, must agree: a name the catalogue places
/// elsewhere, a country it cannot read, or nothing found at all gives the neutral
/// vineyard. A grape, a colour or a brand never places a bottle.
///
/// Foundation only, so `scripts/check-landscapes.sh` can compile it with its cases.
struct VineyardAtlas: Sendable {
    struct Entry: Decodable, Hashable, Sendable, Identifiable {
        let id: String
        /// ISO 3166 code, "XX" for the neutral vineyard.
        let country: String
        let area: String
        let title: String
        let aliases: [String]
        /// The picture's file name in the bundle.
        let file: String
        /// The colour at the top of the picture, carried on above it.
        let sky: String
        /// The ground the picture fades into, under the home's buttons.
        let ground: String
    }

    private struct Catalogue: Decodable {
        let fallback: String
        let assets: [Entry]
    }

    let neutral: Entry
    let entries: [Entry]
    /// Every alias, folded, to the entry it names.
    private let exact: [String: Entry]
    /// The aliases a longer text may contain, the longest first.
    private let contained: [(name: String, entry: Entry)]
    /// The country codes of the catalogue, by every folded name they go by.
    private let countries: [String: String]

    init(data: Data) throws {
        let catalogue = try JSONDecoder().decode(Catalogue.self, from: data)
        guard let neutral = catalogue.assets.first(where: { $0.id == catalogue.fallback }) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "No fallback entry"))
        }
        self.neutral = neutral
        entries = catalogue.assets
        var exact: [String: Entry] = [:]
        for entry in catalogue.assets {
            for alias in entry.aliases {
                let key = Self.folded(alias)
                if !key.isEmpty, exact[key] == nil { exact[key] = entry }
            }
        }
        self.exact = exact
        // Four letters at least, so a short name ("Uco", "Bío") never matches inside
        // an unrelated word.
        contained = exact
            .filter { $0.key.count >= 4 }
            .map { (name: $0.key, entry: $0.value) }
            .sorted { $0.name.count != $1.name.count ? $0.name.count > $1.name.count : $0.name < $1.name }
        countries = Self.countryNames(for: Set(catalogue.assets.map(\.country)).subtracting(["XX"]))
    }

    /// The landscape of a wine.
    func landscape(country: String?, appellation: String?, region: String?) -> Entry {
        var code: String?
        if let country, !Self.folded(country).isEmpty {
            guard let known = countryCode(country) else { return neutral }
            code = known
        }
        for field in [appellation, region] {
            guard let field, let entry = place(field) else { continue }
            if let code, entry.country != code { return neutral }
            return entry
        }
        return neutral
    }

    /// The catalogue's code for a country written as a code or a name, in any
    /// language the app or a label speaks; nil when it is none of them.
    func countryCode(_ text: String) -> String? {
        countries[Self.folded(text)]
    }

    /// The entry a free text names, if any.
    func place(_ text: String) -> Entry? {
        let whole = Self.folded(text)
        guard !whole.isEmpty else { return nil }
        if let hit = exact[whole] { return hit }
        let bare = Self.withoutMentions(whole)
        if let hit = exact[bare] { return hit }
        let padded = " \(bare) "
        return contained.first { candidate in
            // Scripts written without spaces between words (Japanese, Chinese) are
            // read as a run of characters.
            candidate.name.unicodeScalars.contains(where: Self.isUnspaced)
                ? bare.contains(candidate.name)
                : padded.contains(" \(candidate.name) ")
        }?.entry
    }

    // MARK: - Folding

    /// Lower case, without accents, every run of what is neither a letter nor a
    /// digit one space: "L’Étoile" and "l etoile" are one name.
    static func folded(_ text: String) -> String {
        let plain = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .lowercased()
        var words: [String] = []
        var word = String.UnicodeScalarView()
        for scalar in plain.unicodeScalars {
            if CharacterSet.letters.contains(scalar) || CharacterSet.decimalDigits.contains(scalar) {
                word.append(scalar)
            } else if !word.isEmpty {
                words.append(String(word))
                word = String.UnicodeScalarView()
            }
        }
        if !word.isEmpty { words.append(String(word)) }
        return words.joined(separator: " ")
    }

    /// The mentions a label adds before or after the place's name.
    private static let mentions: [String] = [
        "appellation d origine controlee", "appellation d origine protegee", "appellation controlee",
        "appellation", "denominacion de origen calificada", "denominacion de origen",
        "denominazione di origine controllata e garantita", "denominazione di origine controllata",
        "denominacao de origem controlada", "indication geographique protegee",
        "grand cru classe", "premier grand cru classe", "cru classe", "cru bourgeois", "grand cru",
        "premier cru", "1er cru", "gran reserva", "reserva", "riserva", "crianza", "superiore",
        "villages", "aoc", "aop", "igp", "vdp", "docg", "doc", "doca", "dop", "do", "dac", "pdo",
        "pgi", "ava", "qba", "vqa", "wo", "gi", "dao",
    ].sorted { $0.count > $1.count }

    static func withoutMentions(_ folded: String) -> String {
        var text = folded
        var changed = true
        while changed {
            changed = false
            for mention in mentions {
                if text.hasPrefix(mention + " ") {
                    text.removeFirst(mention.count + 1); changed = true
                } else if text.hasSuffix(" " + mention) {
                    text.removeLast(mention.count + 1); changed = true
                }
            }
        }
        return text
    }

    private static func isUnspaced(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF: true
        default: false
        }
    }

    // MARK: - Countries

    /// The languages a country may be written in on a label or by the scan: the
    /// app's seven, and those of the lands the catalogue covers.
    private static let languages = [
        "en", "fr", "de", "es", "it", "ja", "pt", "nl", "ca", "eu", "gl", "hu", "el", "ka", "hy",
        "cs", "sk", "sl", "hr", "sr", "ro", "bg", "he", "ar", "tr", "pl", "sv", "da", "nb", "fi",
        "uk", "ru", "af", "zh", "ko", "hi",
    ]

    /// Names the locales do not give: common short forms and three-letter codes.
    private static let otherNames: [String: String] = [
        "usa": "US", "u s a": "US", "u s": "US", "united states of america": "US", "america": "US",
        "etats unis d amerique": "US", "アメリカ": "US", "米国": "US", "美国": "US",
        "uk": "GB", "england": "GB", "angleterre": "GB", "great britain": "GB", "grande bretagne": "GB",
        "イギリス": "GB", "英国": "GB", "deutschland": "DE", "rsa": "ZA",
        "fra": "FR", "ita": "IT", "esp": "ES", "prt": "PT", "deu": "DE", "aut": "AT", "che": "CH",
        "arg": "AR", "chl": "CL", "aus": "AU", "nzl": "NZ", "zaf": "ZA", "can": "CA", "hun": "HU",
        "grc": "GR", "geo": "GE", "arm": "AM", "isr": "IL", "lbn": "LB", "jpn": "JP", "chn": "CN",
        "ind": "IN", "mex": "MX", "bra": "BR", "ury": "UY", "rou": "RO", "mda": "MD", "svn": "SI",
        "hrv": "HR", "tur": "TR", "mar": "MA", "gbr": "GB",
    ]

    private static func countryNames(for codes: Set<String>) -> [String: String] {
        // Build the 36 Locale instances once rather than re-allocating them per country.
        let locales = languages.map(Locale.init(identifier:))
        var names: [String: String] = [:]
        for code in codes {
            names[folded(code)] = code
            for locale in locales {
                if let name = locale.localizedString(forRegionCode: code) {
                    let key = folded(name)
                    if !key.isEmpty, names[key] == nil { names[key] = code }
                }
            }
        }
        for (name, code) in otherNames where codes.contains(code) {
            names[folded(name)] = code
        }
        return names
    }
}
