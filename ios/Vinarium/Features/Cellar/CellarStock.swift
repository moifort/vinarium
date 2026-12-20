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
    /// the cellar's size is unknown.
    init(id: String, name: String, rows: Int, cols: Int, slots: [Slot]) {
        let ordered = slots.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
        let inside = ordered.filter { $0.row < rows && $0.col < cols }
        let reserve = rows > Self.reserveSide || cols > Self.reserveSide
        self.id = id
        self.name = name
        count = slots.count
        if rows <= 0 || cols <= 0 || inside.isEmpty {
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

    /// The first row or column shown, so the slot sits in the window.
    private static func window(start: Int, count: Int, total: Int) -> Int {
        guard total > count else { return 0 }
        return min(max(start - count / 2, 0), total - count)
    }

    /// Neighbours on a row read as one run: C8, C9, C10 is "C08–10".
    private static func runs(_ slots: [Slot]) -> [String] {
        var result: [String] = []
        var index = 0
        while index < slots.count {
            var end = index
            while end + 1 < slots.count, slots[end + 1].row == slots[index].row,
                  slots[end + 1].colLabel == slots[end].colLabel + 1 {
                end += 1
            }
            let first = slots[index]
            let pad: (Int) -> String = { $0 < 10 ? "0\($0)" : "\($0)" }
            result.append(end == index
                ? "\(first.rowLabel)\(pad(first.colLabel))"
                : "\(first.rowLabel)\(pad(first.colLabel))–\(pad(slots[end].colLabel))")
            index = end + 1
        }
        return result
    }
}
