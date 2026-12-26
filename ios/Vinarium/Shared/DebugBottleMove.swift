#if DEBUG
import os
import SwiftUI

/// Gallery screens for the bottle move sheet, covering single-cellar, multi-cellar,
/// reserve, full, taken-meanwhile and long-name states without a live server.
struct DebugBottleMove: View {
    let kind: Kind

    enum Kind {
        case single, multi, reserve, full, taken, longNames
    }

    private var initialCellar: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-debugCellar"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    private var holdUndo: Bool {
        ProcessInfo.processInfo.arguments.contains("-debugHoldUndo")
    }

    private var undoDelay: Duration {
        holdUndo ? .seconds(60) : .milliseconds(1800)
    }

    var body: some View {
        NavigationStack {
            WineDetailPage(content: .preview)
        }
        .sheet(isPresented: .constant(true)) {
            switch kind {
            case .single:
                let grid = MoveGrid.previewSingle
                BottleMoveScreen(
                    purpose: .place(MoveGrid.previewBottle, from: MovePlace(cellarId: grid.cellar.id, slot: GridSlot(row: 0, col: 0))),
                    cellars: grid.cellars,
                    client: .serving([grid]),
                    undoDelay: undoDelay
                )
            case .multi:
                BottleMoveScreen(
                    purpose: .place(MoveGrid.previewBottle, from: MovePlace(cellarId: "bas", slot: GridSlot(row: 0, col: 0))),
                    cellars: MoveGrid.previewCellars,
                    initialCellarId: initialCellar,
                    client: .preview,
                    undoDelay: undoDelay
                )
            case .reserve:
                let grid = MoveGrid.previewReserve
                let slot = GridSlot(row: 11, col: 47)
                let bottle = grid.slots[slot] ?? MoveGrid.previewBottle
                BottleMoveScreen(
                    purpose: .place(bottle, from: MovePlace(cellarId: grid.cellar.id, slot: slot)),
                    cellars: grid.cellars,
                    client: .serving([grid]),
                    undoDelay: undoDelay
                )
            case .full:
                let grid = MoveGrid.previewFull
                let slot = GridSlot(row: 1, col: 2)
                let bottle = grid.slots[slot] ?? MoveGrid.previewBottle
                BottleMoveScreen(
                    purpose: .place(bottle, from: MovePlace(cellarId: grid.cellar.id, slot: slot)),
                    cellars: grid.cellars,
                    client: .serving([grid]),
                    undoDelay: undoDelay
                )
            case .taken:
                let grid = MoveGrid.previewSingle
                let takenClient = Self.takenClient(for: grid)
                BottleMoveScreen(
                    purpose: .place(MoveGrid.previewBottle, from: MovePlace(cellarId: grid.cellar.id, slot: GridSlot(row: 0, col: 0))),
                    cellars: grid.cellars,
                    client: takenClient,
                    undoDelay: .milliseconds(1000)
                )
            case .longNames:
                let bas = CellarSummary(id: "bas", name: "Cave de la maison de Bourgogne", isPrimary: true, rows: 5, cols: 6)
                let garage = CellarSummary(id: "garage", name: "Garage de mes parents à Lyon", isPrimary: false, rows: 4, cols: 8)
                let cellars = [bas, garage, CellarSummary.cupboard]
                let grids = [
                    MoveGrid.sample(cellar: bas, cellars: cellars, cuvees: CellarCuvee.previews),
                    MoveGrid.sampleGarage(cellar: garage, cellars: cellars),
                    MoveGrid.sample(cellar: CellarSummary.cupboard, cellars: cellars, cuvees: CellarCuvee.cupboard),
                ]
                BottleMoveScreen(
                    purpose: .place(MoveGrid.previewBottle, from: MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
                    cellars: cellars,
                    initialCellarId: initialCellar ?? garage.id,
                    client: .serving(grids),
                    undoDelay: undoDelay
                )
            }
        }
    }

    /// Serves `grid` once, then puts an unexpected bottle in every free slot on the first
    /// reread so tapping any free slot triggers the taken-meanwhile return and bubble.
    private static func takenClient(for grid: MoveGrid) -> BottleMoveClient {
        let reads = OSAllocatedUnfairLock(initialState: 0)
        let newcomer = MoveBottle(id: "newcomer", look: MoveBottle.look(of: CellarCuvee.previews[4].wine))
        return BottleMoveClient(
            grid: { _ in
                let count = reads.withLock { value in
                    value += 1
                    return value
                }
                guard count == 2 else { return grid }
                var occupied = grid.slots
                for row in 0 ..< grid.rows {
                    for col in 0 ..< grid.cols {
                        let slot = GridSlot(row: row, col: col)
                        if occupied[slot] == nil { occupied[slot] = newcomer }
                    }
                }
                return MoveGrid(
                    cellars: grid.cellars, cellar: grid.cellar,
                    rows: grid.rows, cols: grid.cols, slots: occupied, loose: grid.loose
                )
            },
            move: { _, _ in }
        )
    }
}
#endif
