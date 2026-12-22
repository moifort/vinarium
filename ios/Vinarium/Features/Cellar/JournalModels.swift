import Foundation

struct JournalMovement: Sendable {
    let wine: DashboardHistoryEvent
    let actorID: String
    let cellarID: String?
    let cellarName: String?

    // Only the primary cellar can go unnamed: a known cellar without a name is that
    // one. A slot whose cellar was never recorded keeps its position alone.
    var label: String? {
        if case let .cellar(name) = wine.place { return name }
        return cellarName ?? (cellarID == nil ? nil : String(localized: "Cave principale"))
    }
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
    let cellarID: String?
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

    /// A legacy position does not identify a grid, even if only one is left today.
    static func group(_ events: [JournalMovement], calendar: Calendar = .current) -> [Self] {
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
            if wine.hasLeftCellar, let key = movement.cellarID {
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
            days[last].rows.append(JournalRow(
                id: index, wine: wine, cellar: movement.label, cellarID: movement.cellarID, bottles: [wine]
            ))
        }
        return days
    }
}
