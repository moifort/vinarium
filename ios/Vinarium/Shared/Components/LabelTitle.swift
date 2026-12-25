import Foundation

// A scan often reads the whole label as the wine's name: "Château La Tour Blanche
// 1er Cru Classé en 1855 Sauternes". The label has its own places for the
// classification and the appellation, so a name too long for the paper leaves them
// there rather than shrinking what is left of it to an unreadable line.
extension BottleArtwork.LabelText {
    /// The name, then shorter ones to try in turn when the paper cannot hold it: without
    /// the classification, then without the appellation either.
    var titles: [String] {
        let unclassified = Self.name(name, without: classification, keeping: producer)
        // The appellation first: it can hold the classification ("Chassagne-Montrachet 1er Cru").
        let located = Self.name(name, without: appellation, keeping: producer)
        let bare = Self.name(located, without: classification, keeping: producer)
        return [name, unclassified, bare].reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    /// The same text under a name short enough for a label drawn in the style of its region.
    var shortened: Self {
        let title = titles.first { $0.count <= 32 } ?? titles.last ?? name
        return Self(
            producer: producer, name: title, vintage: vintage,
            appellation: appellation, classification: classification, kind: kind
        )
    }

    /// "Château La Tour Blanche" is an estate and its name, which a label often sets apart.
    /// "Clos" and "Mas" stay: they are the name.
    static func estate(of title: String) -> (kind: String, name: String)? {
        let words = title.split(separator: " ", maxSplits: 1).map(String.init)
        guard words.count == 2, estates.contains(key(words[0])), !generic.contains(key(words[1])) else { return nil }
        return (words[0], words[1])
    }

    private static let estates: Set<String> = [
        "chateau", "domaine", "maison", "bodega", "bodegas", "castello", "tenuta", "weingut", "quinta", "schloss",
    ]

    /// What a mention shares with the name is taken out of it, two words at least or the
    /// whole mention: the name often gives only a part ("1er Cru Classé" for a "1er Cru
    /// Classé en 1855"). The producer's own words stay: Margaux is also an appellation.
    private static func name(_ name: String, without mention: String?, keeping producer: String?) -> String {
        guard let mention else { return name }
        let words = name.split(separator: " ").map(String.init)
        let keys = words.map(key), sought = mention.split(separator: " ").map { key(String($0)) }
        let house = producer.map { $0.split(separator: " ").map { key(String($0)) } } ?? []
        let kept = keys.indices.first { !house.isEmpty && keys[$0...].starts(with: house) }.map { $0..<($0 + house.count) } ?? 0..<0
        var shared = 0..<0
        for start in keys.indices {
            for first in sought.indices {
                var length = 0
                while start + length < keys.count, first + length < sought.count, !kept.contains(start + length),
                      keys[start + length] == sought[first + length] { length += 1 }
                if length > shared.count { shared = start..<(start + length) }
            }
        }
        guard !shared.isEmpty, shared.count >= 2 || shared.count == sought.count else { return name }
        // The year of the 1855 classification goes with it, even when the mention leaves it out.
        for tail in [["en", "1855"], ["1855"]] where keys[shared.upperBound...].starts(with: tail) {
            shared = shared.lowerBound..<(shared.upperBound + tail.count)
        }
        let rest = words[..<shared.lowerBound] + words[shared.upperBound...]
        guard rest.contains(where: { !generic.contains(key($0)) }) else { return name }
        return rest.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,-·"))
    }

    /// Words that name no wine by themselves.
    private static let generic: Set<String> = [
        "", "chateau", "domaine", "clos", "mas", "maison", "cave", "de", "du", "des", "la", "le", "les", "et", "en",
        "vieilles", "vignes", "cuvee", "reserve", "grand", "vin", "rouge", "blanc", "rose", "brut",
    ]

    private static func key(_ word: String) -> String {
        let folded = word.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr"))
            .trimmingCharacters(in: .punctuationCharacters)
        return ["premier", "1ere", "premiere"].contains(folded) ? "1er" : folded
    }
}
