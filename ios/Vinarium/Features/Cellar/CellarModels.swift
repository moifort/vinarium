import Foundation

/// One cellar of the household: a named grid, or a place that keeps its bottles without
/// slots. Every household has a primary one, sized at onboarding; Premium adds more.
struct CellarSummary: Codable, Hashable, Identifiable, Sendable {
    let id: String
    /// Nil for a primary cellar nobody named: the app names it.
    let name: String?
    let isPrimary: Bool
    /// A cellar without slots (a cupboard): no row, no column, no capacity.
    var isOpen = false
    var rows: Int = 0
    var cols: Int = 0
    var zones: Int = 1
    var capacity: Int = 0
    var placedCount: Int = 0

    var displayName: String {
        name ?? String(localized: "Cave principale")
    }

    /// Placement pickers use nil for the primary cellar. The cave can also pass
    /// its actual ID when the user explicitly selected the primary cellar.
    var placementID: String? { isPrimary ? nil : id }

    /// The icon that stands for the cellar in a menu or a list, read by `Image(symbol:)`:
    /// stacked bottles come from the app's own symbols.
    var symbol: String { isOpen ? "bottle.pile" : "cabinet" }
    var filledSymbol: String { isOpen ? "bottle.pile" : "cabinet.fill" }
}

extension CellarSummary {
    init(fields c: VinariumGraphQL.CellarFields) {
        self.init(
            id: c.id,
            name: c.name,
            isPrimary: c.isPrimary,
            isOpen: c.layout == .open,
            rows: c.rows,
            cols: c.cols,
            zones: c.zones,
            capacity: c.capacity,
            placedCount: c.placedCount
        )
    }
}

/// The cellar the cave tab was left on, kept like the wine list's filters and
/// forgotten with them when the session ends. Nil shows every cellar, or the
/// only one when there is just one.
enum CellarSelection {
    private static let key = "cellar-selected"

    static func stored() -> String? {
        UserDefaults.standard.string(forKey: key)
    }

    static func save(_ cellarId: String?) {
        if let cellarId {
            UserDefaults.standard.set(cellarId, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}

/// A slot as the household reads it: "B4" while it has one cellar, "Garage · B4"
/// once it has several, so a position never leaves its cellar in doubt. A bottle without
/// a slot reads as its cellar's name alone, however many cellars there are.
enum CellarPositionLabel {
    static func place(
        _ position: String,
        hasSlot: Bool,
        cellarId: String?,
        cellars: [(id: String, name: String?)]
    ) -> BottlePlace {
        guard !hasSlot else { return .slot(text(position, cellarId: cellarId, cellars: cellars)) }
        let cellar = cellars.first { $0.id == cellarId } ?? cellars.first
        return .cellar(cellar?.name ?? String(localized: "Cave principale"))
    }

    static func text(
        _ position: String,
        cellarId: String?,
        cellars: [(id: String, name: String?)]
    ) -> String {
        guard cellars.count > 1, let cellarId,
              let cellar = cellars.first(where: { $0.id == cellarId })
        else { return position }
        let name = cellar.name ?? String(localized: "Cave principale")
        return "\(name) · \(position)"
    }

    /// The cellar's name alone, for a row that shows the slot in a badge of its
    /// own; nil while the household has a single cellar.
    static func cellarName(cellarId: String?, cellars: [(id: String, name: String?)]) -> String? {
        guard cellars.count > 1, let cellar = cellars.first(where: { $0.id == cellarId })
        else { return nil }
        return cellar.name ?? String(localized: "Cave principale")
    }
}

struct CellarBottle: Codable, Identifiable, Sendable {
    let wineId: String
    /// The cellar the bottle stands in.
    var cellarId: String? = nil
    let wine: Wine
    let rowLabel: String
    let colLabel: Int
    /// False in a cellar without slots: the labels are then never shown.
    var hasSlot = true
    let createdAt: Date
    /// The household member who owns this bottle, or nil when it is the viewer's own.
    var ownerName: String?

    var id: String { wineId }
    var position: String { "\(rowLabel)\(colLabel)" }
}

struct CellarSuggestion: Codable, Sendable {
    let row: String
    let col: Int

    enum CodingKeys: String, CodingKey {
        case row = "rowLabel"
        case col = "colLabel"
    }
}

enum HistoryEventType: String, Codable, Sendable {
    case entry = "in"
    case exit = "out"
}

struct HistoryEvent: Codable, Identifiable, Sendable {
    let type: HistoryEventType
    let date: Date
    let wineId: String
    let wineName: String
    let wineBeverageType: BeverageType
    let wineColor: WineColor?
    /// The slot, or the name of a cellar without slots.
    let place: BottlePlace
    /// The household member behind the move, nil when it was you.
    let memberName: String?
    /// The wine's producer; optional so a journal cached before it existed still decodes.
    var producer: String? = nil

    var id: String { "\(wineId)-\(type.rawValue)-\(date.timeIntervalSince1970)" }
}

/// One wine of the cave and where each of its bottles stands, in the cellars read.
/// `wine` is its first bottle, the one its card opens.
struct CellarCuvee: Codable, Identifiable, Sendable {
    let key: String
    let wine: Wine
    let slots: [CuveeSlot]

    var id: String { key }
}

/// What the cellar tab showed last time — the first page of wines and of the
/// journal — kept on disk so a relaunch opens on it.
struct CellarSnapshot: Codable, Sendable {
    let cuvees: [CellarCuvee]
    let history: [HistoryEvent]
    var cellars: [CellarSummary] = []
    /// The cellar the wines were read in, nil for every cellar.
    var cellarId: String? = nil
    /// Every wine of the cellar is here: what is not filled is free.
    var isComplete = false
}

struct CellarRowGroup: Identifiable, Sendable {
    let row: String
    let items: [CellarRowItem]
    var id: String { row }
}

struct CellarRowItem: Identifiable, Sendable {
    let id: String
    let name: String
    /// The producer to set above the name, nil when the name already says it.
    let producer: String?
    let beverageType: BeverageType
    let color: WineColor?
    let vintage: Int?
    let position: String
    let ownerName: String?
}

extension Wine {
    /// In its drinking window, by the home's own rule: a wine with no window is never
    /// ready, one bound alone is enough.
    func isReadyToDrink(in year: Int) -> Bool {
        guard drinkFrom != nil || drinkUntil != nil else { return false }
        return (drinkFrom ?? year) <= year && (drinkUntil ?? year) >= year
    }
}
