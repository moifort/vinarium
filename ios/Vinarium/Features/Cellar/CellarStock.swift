import Foundation

/// One cellar's share of a wine's bottles, as the wine page's cave tile and the
/// cave screen's cards draw it: a small plan with the bottles lit, and their
/// coordinates to read beside it.
struct CellarStock: Identifiable, Equatable, Sendable {
    /// The cellar's id.
    let id: String
    let name: String
    let count: Int
    let plan: Plan
    /// What to read beside the plan, in grid order: "A1" in a small cellar, a run of
    /// neighbours "C8–10" in a large reserve.
    let positions: [String]

    enum Plan: Equatable, Sendable {
        /// The cellar as dots, at most `CellarStock.dotCols` across and `dotRows`
        /// down: a larger cellar shows the window around its first bottle. `lit`
        /// holds the dots with a bottle, numbered row by row in the window.
        case dots(rows: Int, cols: Int, lit: Set<Int>)
        /// A large reserve as `zoneCols` × `zoneRows` rectangles, each covering a
        /// part of the grid; `lit` holds the zones with a bottle, row by row.
        case zones(lit: Set<Int>)
        /// The cellar's size is unknown: a pin stands for it.
        case pin
        /// A cellar without slots: nothing to locate, an icon stands for it.
        case open
    }

    /// A bottle's slot: 0-based indexes and the labels read on the cellar.
    struct Slot: Equatable, Sendable {
        let row: Int
        let col: Int
        let rowLabel: String
        let colLabel: Int
    }

    static let dotCols = 6
    static let dotRows = 5
    static let zoneCols = 10
    static let zoneRows = 5
    /// Past this many rows or columns a cellar is a reserve: drawn in zones, its
    /// neighbouring bottles read as runs.
    static let reserveSide = 12

    init(id: String, name: String, count: Int, plan: Plan, positions: [String]) {
        self.id = id
        self.name = name
        self.count = count
        self.plan = plan
        self.positions = positions
    }

    /// The share of a cellar `rows` × `cols` holding `slots`; a size of zero means
    /// the cellar's size is unknown. `slotless` bottles stand in the cellar without a
    /// slot: they count, and leave nothing to draw nor to read.
    init(id: String, name: String, rows: Int, cols: Int, slots: [Slot], slotless: Int = 0) {
        let ordered = slots.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
        let inside = ordered.filter { $0.row < rows && $0.col < cols }
        let reserve = rows > Self.reserveSide || cols > Self.reserveSide
        self.id = id
        self.name = name
        count = slots.count + slotless
        if slots.isEmpty, slotless > 0 {
            plan = .open
        } else if rows <= 0 || cols <= 0 || inside.isEmpty {
            plan = .pin
        } else if reserve {
            plan = .zones(lit: Set(inside.map { slot in
                let zoneRow = min(Self.zoneRows - 1, slot.row * Self.zoneRows / rows)
                let zoneCol = min(Self.zoneCols - 1, slot.col * Self.zoneCols / cols)
                return zoneRow * Self.zoneCols + zoneCol
            }))
        } else {
            let shownCols = min(cols, Self.dotCols)
            let shownRows = min(rows, Self.dotRows)
            let firstCol = Self.window(start: inside[0].col, count: shownCols, total: cols)
            let firstRow = Self.window(start: inside[0].row, count: shownRows, total: rows)
            plan = .dots(rows: shownRows, cols: shownCols, lit: Set(inside.compactMap { slot in
                let row = slot.row - firstRow
                let col = slot.col - firstCol
                guard (0..<shownRows).contains(row), (0..<shownCols).contains(col) else { return nil }
                return row * shownCols + col
            }))
        }
        positions = reserve ? Self.runs(ordered) : ordered.map { "\($0.rowLabel)\($0.colLabel)" }
    }

    /// The share of a cellar as the server lists the wine's bottles in it.
    init(id: String, name: String, rows: Int, cols: Int, bottles: [CuveeSlot]) {
        let placed = bottles.filter(\.hasSlot)
        self.init(
            id: id, name: name, rows: rows, cols: cols,
            slots: placed.map { .init(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel) },
            slotless: bottles.count - placed.count
        )
    }

    /// The first row or column shown, so the slot sits in the window.
    private static func window(start: Int, count: Int, total: Int) -> Int {
        guard total > count else { return 0 }
        return min(max(start - count / 2, 0), total - count)
    }

    /// Neighbours on a row read as one run: C8, C9, C10 is "C08–10".
    private static func runs(_ slots: [Slot]) -> [String] {
        runGroups(slots).map(runLabel)
    }

    /// The slots in grid order, neighbours on a row gathered into one run.
    static func runGroups(_ slots: [Slot]) -> [[Slot]] {
        let ordered = slots.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
        var result: [[Slot]] = []
        for slot in ordered {
            if let last = result.last?.last, last.row == slot.row, slot.colLabel == last.colLabel + 1 {
                result[result.count - 1].append(slot)
            } else {
                result.append([slot])
            }
        }
        return result
    }

    /// A run as the reserve reads it: "C08–10", or "X92" alone.
    static func runLabel(_ run: [Slot]) -> String {
        guard let first = run.first, let last = run.last else { return "" }
        let pad: (Int) -> String = { $0 < 10 ? "0\($0)" : "\($0)" }
        return run.count == 1
            ? "\(first.rowLabel)\(pad(first.colLabel))"
            : "\(first.rowLabel)\(pad(first.colLabel))–\(pad(last.colLabel))"
    }

    /// Column-only runs on one row: C8, C9, C10 is "08–10", and C1 alone is "01".
    static func columnRuns(_ slots: [Slot]) -> [String] {
        runGroups(slots).compactMap { run in
            guard let first = run.first, let last = run.last else { return nil }
            let pad: (Int) -> String = { $0 < 10 ? "0\($0)" : "\($0)" }
            return run.count == 1 ? pad(first.colLabel) : "\(pad(first.colLabel))–\(pad(last.colLabel))"
        }
    }
}
