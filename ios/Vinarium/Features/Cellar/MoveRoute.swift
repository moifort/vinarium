import Foundation

/// The line under the move's title: where the bottle leaves from and where it goes. A
/// cellar is named once, and never while the household has only one.
struct MoveRoute: Equatable, Sendable {
    let from: Side
    let to: Side
    /// Another bottle comes back the other way.
    var isExchange = false

    struct Side: Equatable, Sendable {
        /// The cellar's tag, nil when its name says nothing new.
        var cellar: Cellar?
        var slot: Slot?
    }

    struct Cellar: Equatable, Sendable {
        let id: String
        let name: String
    }

    enum Slot: Equatable, Sendable {
        /// Not chosen yet.
        case open
        /// "A02".
        case at(String)
    }

    /// One end of the move while it is being chosen.
    enum End: Equatable, Sendable {
        case known(MovePlace)
        /// Only the cellar looked into is known.
        case choosing(cellarId: String?)

        var cellarId: String? {
            switch self {
            case let .known(place): place.cellarId
            case let .choosing(id): id
            }
        }
    }

    init(from: Side, to: Side, isExchange: Bool = false) {
        self.from = from
        self.to = to
        self.isExchange = isExchange
    }

    init(from: End, to: End, isExchange: Bool = false, cellars: [CellarSummary]) {
        let isElsewhere = from.cellarId != to.cellarId
        self.init(
            from: Self.side(from, isNamed: cellars.count > 1, cellars: cellars),
            to: Self.side(to, isNamed: cellars.count > 1 && isElsewhere, cellars: cellars),
            isExchange: isExchange
        )
    }

    private static func side(_ end: End, isNamed: Bool, cellars: [CellarSummary]) -> Side {
        let summary = cellars.first { $0.id == end.cellarId }
        let cellar = summary.map { Cellar(id: $0.id, name: $0.displayName) }
        switch end {
        case let .known(place):
            // Without a slot, the name is all there is to read.
            guard let slot = place.slot else { return Side(cellar: cellar) }
            return Side(cellar: isNamed ? cellar : nil, slot: .at(slot.label))
        case .choosing:
            if isNamed, summary?.isOpen == true { return Side(cellar: cellar) }
            return Side(cellar: isNamed ? cellar : nil, slot: .open)
        }
    }

    /// "De Cave du bas A01 vers Garage B04", without the end still to choose.
    var spoken: String {
        switch (from.spoken, to.spoken) {
        case let (from?, to?): String(localized: "De \(from) vers \(to)")
        case let (from?, nil): String(localized: "De \(from)")
        case let (nil, to?): String(localized: "Vers \(to)")
        case (nil, nil): ""
        }
    }
}

private extension MoveRoute.Side {
    var spoken: String? {
        if slot == .open { return nil }
        var parts = [cellar?.name]
        if case let .at(label) = slot { parts.append(label) }
        let text = parts.compactMap(\.self).joined(separator: " ")
        return text.isEmpty ? nil : text
    }
}
