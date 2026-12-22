import Foundation

/// Where a bottle stands, as it is read: a slot of a grid ("B4", "Garage · B4"), or the
/// name of a cellar that keeps no slots. The two are drawn apart: a name is never split
/// into a row and a column, even when it reads like one.
enum BottlePlace: Codable, Hashable, Sendable {
    case slot(String)
    case cellar(String)

    var text: String {
        switch self {
        case let .slot(text), let .cellar(text): text
        }
    }

    var isEmpty: Bool { text.isEmpty }

    /// The place read out: "Position B4", or the cellar's name alone.
    var spoken: String {
        switch self {
        case let .slot(text): String(localized: "Position \(text)")
        case let .cellar(name): name
        }
    }
}

extension BottlePlace {
    /// A move as the journal recorded it: its slot, or the cellar's name when it kept none.
    static func journal(_ position: String, hasSlot: Bool, cellarName: String?) -> BottlePlace {
        hasSlot ? .slot(position) : .cellar(cellarName ?? String(localized: "Cave principale"))
    }
}

/// A literal is a slot: "A1".
extension BottlePlace: ExpressibleByStringLiteral {
    init(stringLiteral value: String) { self = .slot(value) }
}
