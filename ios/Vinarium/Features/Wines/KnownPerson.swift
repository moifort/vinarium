import Foundation

/// What a person did around a bottle. Each field that asks for a name asks for one of these.
enum PersonRole: Sendable {
    case giver, recipient, recommender, companion
}

/// Someone already named on a bottle, offered as a shortcut wherever a person is asked.
struct KnownPerson: Codable, Equatable, Sendable {
    let name: String
    var gave = 0
    var received = 0
    var recommended = 0
    var tasted = 0
    /// When this iPhone last chose them. The server only knows how many bottles name them.
    var lastChosen: Date?
    /// Never leaves this iPhone.
    var thumbnail: Data?

    var companion: TastingCompanion { .init(name: name, thumbnail: thumbnail) }

    private var total: Int { gave + received + recommended + tasted }

    func bottles(as role: PersonRole) -> Int {
        switch role {
        case .giver: gave
        case .recipient: received
        case .recommender: recommended
        case .companion: tasted
        }
    }

    mutating func markChosen(as role: PersonRole, at date: Date) {
        lastChosen = date
        switch role {
        case .giver: gave = max(gave, 1)
        case .recipient: received = max(received, 1)
        case .recommender: recommended = max(recommended, 1)
        case .companion: tasted = max(tasted, 1)
        }
    }

    /// Whoever already played this part, the last chosen first, then the most named.
    static func precedes(_ lhs: Self, _ rhs: Self, for role: PersonRole) -> Bool {
        let (left, right) = (lhs.bottles(as: role), rhs.bottles(as: role))
        if (left > 0) != (right > 0) { return left > 0 }
        let (leftDate, rightDate) = (lhs.lastChosen ?? .distantPast, rhs.lastChosen ?? .distantPast)
        if leftDate != rightDate { return leftDate > rightDate }
        if left != right { return left > right }
        if lhs.total != rhs.total { return lhs.total > rhs.total }
        return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
    }
}

extension Array where Element == KnownPerson {
    /// The order a field opens on: whoever it already names, then the likeliest.
    func suggested(for role: PersonRole, chosen: [String]) -> [String] {
        let sorted = sorted { KnownPerson.precedes($0, $1, for: role) }.map(\.name)
        return sorted.filter(chosen.contains) + sorted.filter { !chosen.contains($0) }
    }
}

extension Array where Element == String {
    /// The names a text looks for: all of them for nothing or for one of them in full.
    func narrowed(by typed: String) -> [String] {
        typed.isEmpty || contains(typed) ? self : filter { $0.matchesName(typed: typed) }
    }
}

extension String {
    /// Every word typed starts a word of this name, whatever the accents and the case:
    /// "cle" finds "Jean-Clément Roy".
    func matchesName(typed: String) -> Bool {
        let words = Self.nameWords(self)
        return Self.nameWords(typed).allSatisfy { start in words.contains { $0.hasPrefix(start) } }
    }

    private static func nameWords(_ text: String) -> [String] {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}
