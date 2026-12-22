import Foundation

struct JournalMovement: Sendable {
    let wine: DashboardHistoryEvent
    let actorID: String
}

enum JournalFilter: CaseIterable {
    case all, entries, exits

    func accepts(_ event: DashboardHistoryEvent) -> Bool {
        switch self {
        case .all: true
        case .entries: event.isEntry
        case .exits: event.hasLeftCellar
        }
    }
}

struct JournalRow: Identifiable {
    let id: Int
    let wine: DashboardHistoryEvent
    let cellar: String?
    var bottles: [DashboardHistoryEvent]

    var slots: [BottlePlace] {
        bottles.map(\.place).filter { if case .slot = $0 { true } else { false } }
    }
}

struct JournalDay: Identifiable {
    let id: Date
    var rows: [JournalRow]

    // beverageId identifies one bottle. Match the cellar's sameWineKey across
    // bottles, keeping a household member's removals separate from every other's.
    private struct Exit: Hashable {
        let type: BeverageType
        let producer: String
        let name: String
        let vintage: Int?
        let actor: String
        let cellar: String
    }

    private static func normalized(_ value: String?) -> String {
        (value ?? "").folding(options: .diacriticInsensitive, locale: nil)
            .lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The API carries a name for open cellars but no grid ID. With several
    /// possible grids the position alone cannot identify the cellar.
    static func group(
        _ events: [JournalMovement], cellars: [CellarSummary], calendar: Calendar = .current
    ) -> [Self] {
        let grids = cellars.filter { !$0.isOpen }
        var days: [JournalDay] = []
        var exits: [Exit: Int] = [:]
        for (index, movement) in events.enumerated() {
            let wine = movement.wine
            let day = calendar.startOfDay(for: wine.date)
            if day != days.last?.id {
                days.append(JournalDay(id: day, rows: []))
                exits.removeAll(keepingCapacity: true)
            }
            let last = days.count - 1
            let label: String?
            let key: String?
            switch wine.place {
            case let .cellar(name):
                label = name
                key = cellars.count(where: { $0.isOpen && $0.displayName == name }) > 1 ? nil : "open:" + name
            case .slot:
                let grid = grids.count == 1 ? grids.first : nil
                label = cellars.count > 1 ? grid?.displayName : nil
                key = grid.map { "grid:" + $0.id }
            }
            if wine.hasLeftCellar, let key {
                let exit = Exit(
                    type: wine.wineBeverageType, producer: normalized(wine.producer),
                    name: normalized(wine.wineName), vintage: wine.wineVintage,
                    actor: movement.actorID, cellar: key
                )
                if let row = exits[exit] {
                    days[last].rows[row].bottles.append(wine)
                    continue
                }
                exits[exit] = days[last].rows.count
            }
            days[last].rows.append(JournalRow(id: index, wine: wine, cellar: label, bottles: [wine]))
        }
        return days
    }
}
