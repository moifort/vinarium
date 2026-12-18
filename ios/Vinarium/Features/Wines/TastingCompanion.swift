import Foundation

/// Only the name is part of the shared tasting record. Keep the optional
/// thumbnail with the draft until the user actually saves that record.
struct TastingCompanion: Equatable, Sendable {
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

    var names: [String] { map(\.name) }

    var thumbnails: [String: Data] {
        reduce(into: [:]) { $0[$1.name] = $1.thumbnail }
    }

    var shortNames: String {
        if count == 1 { return first?.name ?? "" }
        let firstNames = names.map { $0.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? $0 }
        var shown = prefix(3).enumerated().map { index, person in
            let first = firstNames[index]
            return firstNames.firstIndex(of: first) == firstNames.lastIndex(of: first) ? first : person.name
        }
        if count > 3 { shown.append(String(localized: "\(count - 3) autres")) }
        return shown.formatted(.list(type: .and))
    }
}
