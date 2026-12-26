import Foundation

/// A slot of a cellar's grid, counted from zero as the server does.
struct GridSlot: Hashable, Comparable, Sendable {
    let row: Int
    let col: Int

    init(row: Int, col: Int) {
        self.row = row
        self.col = col
    }

    /// The slot behind the labels read on the cellar: "A", 1.
    init(rowLabel: String, colLabel: Int) {
        row = rowLabel.unicodeScalars.first.map { Int($0.value) - 65 } ?? 0
        col = colLabel - 1
    }

    static func letter(_ row: Int) -> String {
        UnicodeScalar(65 + min(max(row, 0), 25)).map(String.init) ?? "A"
    }

    var rowLabel: String { Self.letter(row) }
    var colLabel: Int { col + 1 }
    /// "A2", as the server and the accessibility identifiers write it.
    var position: String { "\(rowLabel)\(colLabel)" }
    /// "A02", as the tags read it.
    var label: String { SlotTarget.label(row: rowLabel, col: colLabel) }
    /// "02", under the row's own tab.
    var column: String { colLabel < 10 ? "0\(colLabel)" : "\(colLabel)" }

    static func < (lhs: Self, rhs: Self) -> Bool { (lhs.row, lhs.col) < (rhs.row, rhs.col) }
}

/// Where a bottle stands or goes: a slot of a cellar, or the cellar alone when it keeps
/// no slots, or beside them, in a case.
struct MovePlace: Hashable, Sendable {
    let cellarId: String
    var slot: GridSlot?
}

/// A bottle as the move draws it. `look` is its wine's: every bottle of a wine shares one,
/// so a cellar full of the same wine draws it once.
struct MoveBottle: Identifiable, Equatable, Sendable {
    let id: String
    let look: CaveCuveeCard.Item

    func isSameWine(as other: MoveBottle) -> Bool { look.id == other.look.id }

    /// What tells a wine from another: two bottles alike on all of it are the same to move.
    static func wineKey(_ wine: Wine) -> String {
        [
            CaveSearch.fold(wine.name), wine.domain.map(CaveSearch.fold) ?? "",
            wine.vintage.map(String.init) ?? "", wine.beverageType.rawValue,
            wine.color?.rawValue ?? "", wine.subtype?.rawValue ?? "",
        ].joined(separator: "|")
    }

    static func look(of wine: Wine) -> CaveCuveeCard.Item {
        CaveCuveeCard.Item(cuvee: CellarCuvee(key: wineKey(wine), wine: wine, slots: []))
    }
}

extension MoveBottle {
    /// Built from a bottle's detail page before its cellar is read.
    init(detail: UserWineDetail) {
        let wine = Wine(
            id: detail.id,
            name: detail.name,
            beverageType: detail.beverageType,
            color: detail.color,
            subtype: detail.subtype,
            domain: detail.domain,
            vintage: detail.vintage,
            appellation: detail.appellation,
            region: detail.region,
            country: detail.country,
            classification: detail.classification,
            purchasePrice: detail.purchasePrice,
            drinkFrom: detail.drinkFrom,
            drinkUntil: detail.drinkUntil,
            isInCellar: true,
            labelFamily: detail.labelFamily,
            labelTraits: detail.labelTraits,
            createdAt: detail.createdAt,
            updatedAt: detail.updatedAt
        )
        self.init(id: detail.id, look: Self.look(of: wine))
    }
}

/// A bottle going from one place to another, and the one it trades with.
struct BottleMove: Equatable, Sendable {
    let bottle: MoveBottle
    let from: MovePlace
    let to: MovePlace
    /// The bottle standing at the destination, sent back to `from`.
    var traded: MoveBottle?
}

/// One cellar as a move draws it: the bottle in each slot, and those standing without one.
struct MoveGrid: Equatable, Sendable {
    let cellars: [CellarSummary]
    let cellar: CellarSummary
    let rows: Int
    let cols: Int
    private(set) var slots: [GridSlot: MoveBottle]
    private(set) var loose: [MoveBottle]

    init(cellars: [CellarSummary], cellar: CellarSummary, rows: Int, cols: Int, slots: [GridSlot: MoveBottle], loose: [MoveBottle]) {
        self.cellars = cellars
        self.cellar = cellar
        self.rows = rows
        self.cols = cols
        self.slots = slots
        self.loose = loose
    }

    /// Nil when the household has no such cellar.
    init?(_ grid: CellarGrid, cellarId: String?) {
        guard let cellar = grid.shownCellar(cellarId) else { return nil }
        var looks: [String: CaveCuveeCard.Item] = [:]
        var slots: [GridSlot: MoveBottle] = [:]
        var loose: [MoveBottle] = []
        let placed = grid.bottles
            .map { (GridSlot(rowLabel: $0.rowLabel, colLabel: $0.colLabel), $0) }
            .sorted { $0.0 < $1.0 }
        for (slot, held) in placed {
            let key = MoveBottle.wineKey(held.wine)
            let look = looks[key] ?? MoveBottle.look(of: held.wine)
            looks[key] = look
            let bottle = MoveBottle(id: held.wineId, look: look)
            if held.hasSlot, !cellar.isOpen { slots[slot] = bottle } else { loose.append(bottle) }
        }
        self.init(
            cellars: grid.cellars, cellar: cellar,
            rows: cellar.isOpen ? 0 : min(grid.rows, 26), cols: cellar.isOpen ? 0 : grid.cols,
            slots: slots, loose: loose
        )
    }

    var freeCount: Int { max(0, rows * cols - slots.count) }

    /// Where a bottle stands in this cellar.
    func place(of id: String) -> MovePlace? {
        if let slot = slots.first(where: { $0.value.id == id })?.key { return MovePlace(cellarId: cellar.id, slot: slot) }
        return loose.contains { $0.id == id } ? MovePlace(cellarId: cellar.id) : nil
    }

    func bottle(at place: MovePlace) -> MoveBottle? {
        guard place.cellarId == cellar.id else { return nil }
        return place.slot.flatMap { slots[$0] }
    }

    /// The cellar once the move is done, whichever end of it stands here.
    mutating func apply(_ move: BottleMove) {
        if move.from.cellarId == cellar.id { put(move.traded, replacing: move.bottle, at: move.from.slot) }
        if move.to.cellarId == cellar.id { put(move.bottle, replacing: move.traded, at: move.to.slot) }
    }

    private mutating func put(_ bottle: MoveBottle?, replacing gone: MoveBottle?, at slot: GridSlot?) {
        if let slot {
            slots[slot] = bottle
        } else {
            loose.removeAll { $0.id == gone?.id }
            if let bottle { loose.insert(bottle, at: 0) }
        }
    }

    // MARK: - What is shown

    struct Row: Identifiable, Equatable, Sendable {
        let row: Int
        let slots: [GridSlot]
        var id: Int { row }
        var label: String { GridSlot.letter(row) }
    }

    /// Bottles standing without a slot, gathered by wine: nothing tells two of one wine apart.
    struct LooseWine: Identifiable, Equatable, Sendable {
        let bottle: MoveBottle
        let count: Int
        var id: String { bottle.look.id }
    }

    struct LooseKind: Identifiable, Equatable, Sendable {
        let title: String
        let wines: [LooseWine]
        var id: String { title }
    }

    /// The rows with something to show: every slot, the free ones alone, or what a search
    /// finds. `kept` stays whatever the filter: a bottle just put down is never taken away.
    func shownRows(freeOnly: Bool = false, search: String = "", keeping kept: GridSlot? = nil) -> [Row] {
        guard rows > 0, cols > 0 else { return [] }
        let filter = SlotSearch(search, rows: rows, cols: cols)
        return (0 ..< rows).compactMap { row in
            let shown = (0 ..< cols).map { GridSlot(row: row, col: $0) }.filter { slot in
                if slot == kept { return true }
                if let filter { return filter.finds(slot, holding: slots[slot]) }
                return !freeOnly || slots[slot] == nil
            }
            return shown.isEmpty ? nil : Row(row: row, slots: shown)
        }
    }

    /// The bottles without a slot, the wines by colour first, then the other drinks in the
    /// order they came in, as the cave lines them up.
    func looseKinds(search: String = "") -> [LooseKind] {
        var kinds: [(title: String, rank: Int, wines: [LooseWine])] = []
        for wine in looseWines(search: search) {
            let title = wine.bottle.look.kind
            if let index = kinds.firstIndex(where: { $0.title == title }) {
                kinds[index].wines.append(wine)
            } else {
                kinds.append((title, wine.bottle.look.kindRank, [wine]))
            }
        }
        return kinds.enumerated()
            .sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }
            .map { LooseKind(title: $0.element.title, wines: $0.element.wines) }
    }

    func looseWines(search: String = "") -> [LooseWine] {
        let words = SlotSearch.words(search)
        var order: [String] = []
        var held: [String: [MoveBottle]] = [:]
        for bottle in loose where words.allSatisfy(bottle.look.facts.text.contains) {
            if held[bottle.look.id] == nil { order.append(bottle.look.id) }
            held[bottle.look.id, default: []].append(bottle)
        }
        return order.compactMap { key in
            held[key].flatMap { bottles in bottles.first.map { LooseWine(bottle: $0, count: bottles.count) } }
        }
    }
}

/// What is typed to find a slot: "M47", "m 47" and "m" name slots of the cellar, anything
/// else is looked for in its wines.
private struct SlotSearch {
    private let row: Int?
    private let digits: String
    private let words: [String]

    /// Nil when nothing is typed.
    init?(_ text: String, rows: Int, cols: Int) {
        words = Self.words(text)
        guard !words.isEmpty else { return nil }
        let compact = words.joined().filter { $0 != "-" }
        digits = String(compact.dropFirst())
        let typedRow = compact.first.flatMap { $0.asciiValue }.map { Int($0) - 97 }
        let namesSlot = typedRow.map { (0 ..< rows).contains($0) } == true
            && digits.count <= 3 && digits.allSatisfy { $0.isASCII && $0.isNumber }
            && (Int(digits) ?? 0) <= cols
        row = namesSlot ? typedRow : nil
    }

    func finds(_ slot: GridSlot, holding bottle: MoveBottle?) -> Bool {
        guard let row else {
            guard let bottle else { return false }
            return words.allSatisfy(bottle.look.facts.text.contains)
        }
        guard slot.row == row else { return false }
        guard let col = Int(digits), col > 0 else {
            // "A0" still being typed: the columns written with a leading zero.
            return digits.isEmpty || slot.colLabel < 10
        }
        return slot.colLabel == col
    }

    static func words(_ text: String) -> [String] {
        CaveSearch.fold(text).split(whereSeparator: \.isWhitespace).map(String.init)
    }
}

extension CellarGrid {
    /// The cellar this grid is of: the one asked for, or the primary.
    func shownCellar(_ id: String?) -> CellarSummary? {
        cellars.first { $0.id == id } ?? cellars.first(where: \.isPrimary)
    }
}
