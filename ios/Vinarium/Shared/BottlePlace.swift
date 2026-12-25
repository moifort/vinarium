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

/// The cellar a movement was recorded in, for the tag that stands before its slot.
struct MovementCellar: Codable, Hashable, Sendable {
    let id: String?
    let name: String

    /// Only the primary cellar can go unnamed: a known cellar without a name is that
    /// one. Nil when none was recorded: the slot then stands alone.
    init?(id: String?, name: String?) {
        guard let name = name ?? (id == nil ? nil : String(localized: "Cave principale")) else { return nil }
        self.id = id
        self.name = name
    }

    /// A slot leaves its cellar in doubt once the household has several, or when the
    /// movement happened in one that is gone.
    func needsNaming(among cellarIDs: [String]) -> Bool {
        if cellarIDs.count > 1 { return true }
        guard let id, let only = cellarIDs.first else { return false }
        return id != only
    }

    /// What a movement at `place` keeps of its cellar: a name to put before the slot, or,
    /// without slots, the id that holds its tag's color through a rename.
    func shown(at place: BottlePlace, among cellarIDs: [String]) -> MovementCellar? {
        if case .cellar = place { return self }
        return needsNaming(among: cellarIDs) ? self : nil
    }

    /// Each movement keeps the name its cellar had that day: a rename is not a move.
    func isSame(as other: MovementCellar) -> Bool {
        if let id, let otherID = other.id { return id == otherID }
        return name == other.name
    }
}

/// A literal is a slot: "A1".
extension BottlePlace: ExpressibleByStringLiteral {
    init(stringLiteral value: String) { self = .slot(value) }
}
