import Foundation

/// What the rails of one cellar keep: every slot in its physical order, the free ones,
/// the filled ones, or the bottles in their drinking window.
enum CaveFilter: CaseIterable, Identifiable {
    case all, free, occupied, ready

    var id: Self { self }

    var label: String {
        switch self {
        case .all: String(localized: "Tout")
        case .free: String(localized: "Libres")
        case .occupied: String(localized: "Occupées")
        case .ready: String(localized: "À boire")
        }
    }
}

/// A slot of a cellar, named as it is read on it.
struct SlotTarget: Identifiable, Equatable, Sendable {
    let cellarId: String
    let cellarName: String
    let rowLabel: String
    let colLabel: Int

    var id: String { "\(cellarId)-\(position)" }
    /// "A2", as the server and the journal write it.
    var position: String { "\(rowLabel)\(colLabel)" }
    /// "A02", as the cave's tags read it.
    var label: String { SlotChoice.label(row: rowLabel, col: colLabel) }
}

/// One line of the move sheets: a slot, and the bottle standing in it.
struct SlotChoice: Identifiable, Equatable, Sendable {
    let rowLabel: String
    let colLabel: Int
    /// Nil for a free slot.
    var bottle: Bottle?
    /// The cellar's name for a bottle standing without a slot, whose labels then only
    /// tell it apart from the others.
    var slotlessIn: String?
    /// How many bottles read the same as this one, itself included: only those without
    /// a slot are gathered, nothing would tell their lines apart.
    var count = 1

    struct Bottle: Equatable, Sendable {
        let id: String
        let name: String
        /// Vintage and producer.
        let detail: String?
    }

    var id: String { "\(rowLabel)\(colLabel)" }
    var label: String { Self.label(row: rowLabel, col: colLabel) }
    /// Where the bottle stands, as a move reads it.
    var place: BottlePlace { slotlessIn.map { .cellar($0) } ?? .slot(label) }

    static func label(row: String, col: Int) -> String {
        "\(row)\(col < 10 ? "0" : "")\(col)"
    }
}

extension SlotChoice.Bottle {
    init(_ bottle: CellarBottle) {
        let detail = [bottle.wine.vintage.map(String.init), bottle.wine.listDomain]
            .compactMap(\.self).joined(separator: " · ")
        self.init(id: bottle.wineId, name: bottle.wine.name, detail: detail.isEmpty ? nil : detail)
    }
}

extension SlotChoice {
    /// Every slot of a grid, row by row, with the bottle each one holds.
    static func all(in grid: CellarGrid) -> [SlotChoice] {
        let bottles = Dictionary(grid.bottles.filter(\.hasSlot).map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        return (0..<grid.rows).flatMap { row in
            let letter = String(UnicodeScalar(UInt8(65 + row)))
            return (1...max(1, grid.cols)).map { col in
                SlotChoice(
                    rowLabel: letter, colLabel: col,
                    bottle: bottles["\(letter)\(col)"].map(Bottle.init)
                )
            }
        }
    }

    /// What a free slot can be filled with: a grid's slots, then the bottles standing
    /// without one; those alone in a cellar without slots. Bottles without a slot that
    /// read the same share one line, which moves the first.
    static func movable(in grid: CellarGrid, cellarName: String) -> [SlotChoice] {
        var loose: [SlotChoice] = []
        for held in grid.bottles where grid.isOpen || !held.hasSlot {
            let bottle = Bottle(held)
            if let same = loose.firstIndex(where: { $0.bottle?.name == bottle.name && $0.bottle?.detail == bottle.detail }) {
                loose[same].count += 1
            } else {
                loose.append(SlotChoice(
                    rowLabel: "-", colLabel: held.colLabel, bottle: bottle, slotlessIn: cellarName
                ))
            }
        }
        return grid.isOpen ? loose : all(in: grid) + loose
    }

    struct Match: Identifiable, Equatable {
        let choice: SlotChoice
        /// The search names this slot, or its row.
        let isNamed: Bool
        var id: String { choice.id }
    }

    /// The lines answering a search, the slots it names first: "A1", "a01" and "A 1" are
    /// one slot, "A" is the whole row; anything else is looked for in the wines. Free
    /// slots only come with `includesFree`, or when the search names one exactly.
    static func matches(_ search: String, in choices: [SlotChoice], includesFree: Bool) -> [Match] {
        let query = fold(search)
        guard !query.isEmpty else {
            return choices.filter { includesFree || $0.bottle != nil }.map { Match(choice: $0, isNamed: false) }
        }
        let named = SlotQuery(query)
        let words = query.split(separator: " ")
        let free = fold(String(localized: "Place libre"))
        var first: [Match] = []
        var rest: [Match] = []
        for choice in choices {
            if let named, choice.slotlessIn == nil, named.matches(choice), choice.bottle != nil || includesFree || named.isExact {
                first.append(Match(choice: choice, isNamed: true))
            } else if let bottle = choice.bottle {
                let text = fold([bottle.name, bottle.detail ?? ""].joined(separator: " "))
                if words.allSatisfy({ text.contains($0) }) { rest.append(Match(choice: choice, isNamed: false)) }
            } else if includesFree, query.count > 1, free.contains(query) {
                rest.append(Match(choice: choice, isNamed: false))
            }
        }
        return first + rest
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// A search read as a slot: a row letter, then the start of a column or none.
    private struct SlotQuery {
        let row: String
        let digits: String
        let col: Int?

        init?(_ query: String) {
            let compact = query.filter { $0 != " " && $0 != "-" }
            guard let letter = compact.first, letter.isASCII, letter.isLetter else { return nil }
            let digits = compact.dropFirst()
            guard digits.count <= 3, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            row = letter.uppercased()
            self.digits = String(digits)
            col = Int(digits).flatMap { $0 > 0 ? $0 : nil }
        }

        var isExact: Bool { col != nil }

        func matches(_ choice: SlotChoice) -> Bool {
            guard choice.rowLabel == row else { return false }
            if let col { return choice.colLabel == col }
            // "A0" still being typed: the columns written with a leading zero.
            return digits.isEmpty || choice.colLabel < 10
        }
    }
}
