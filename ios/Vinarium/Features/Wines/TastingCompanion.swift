import Foundation

/// Only the name is part of the shared tasting record. Keep the optional
/// thumbnail with the draft until the user actually saves that record.
struct TastingCompanion: Codable, Equatable, Sendable {
    let name: String
    var thumbnail: Data?

    var initials: String {
        let words = name.split(whereSeparator: \.isWhitespace)
        let first = words.first?.prefix(1) ?? ""
        let last = words.count > 1 ? words.last?.prefix(1) ?? "" : ""
        return (String(first) + last).uppercased()
    }
}

extension Array where Element == TastingCompanion {
    /// The server stores one entry per name. Picking an existing entry again
    /// replaces its portrait, including a contact typed manually the first time.
    mutating func select(_ person: TastingCompanion) {
        if let index = firstIndex(where: { $0.name == person.name }) {
            self[index] = person
        } else {
            append(person)
        }
    }

    /// Tapping a shortcut adds the person, tapping it again takes them away.
    mutating func toggle(_ person: TastingCompanion) {
        if names.contains(person.name) {
            removeAll { $0.name == person.name }
        } else {
            append(person)
        }
    }

    var names: [String] { map(\.name) }

    var thumbnails: [String: Data] {
        reduce(into: [:]) { $0[$1.name] = $1.thumbnail }
    }

    var firstNames: String {
        names.map { $0.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? $0 }
            .joined(separator: ", ")
    }
}

/// The portraits kept with one bottle, beside those of the tasting. A giver and a
/// recommender are kept apart even under one name: replacing one leaves the other.
struct WineContactPhotos: Codable, Equatable, Sendable {
    var giver: TastingCompanion?
    var recommender: TastingCompanion?

    func matching(giver name: String?, recommender advice: String?) -> Self {
        Self(
            giver: giver?.name == name && giver?.thumbnail != nil ? giver : nil,
            recommender: recommender?.name == advice && recommender?.thumbnail != nil ? recommender : nil
        )
    }
}
