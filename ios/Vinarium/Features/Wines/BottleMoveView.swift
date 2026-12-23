import SwiftUI

/// Moves a bottle to another slot, a free one or one it trades with, in its cellar or
/// another of the household's, or to a cellar without slots.
struct BottleMoveView: View {
    let wineId: String
    let wineName: String
    let currentRow: String
    let currentCol: Int
    /// The cellar the bottle stands in.
    var currentCellarId: String? = nil
    /// False when the bottle stands in a cellar without slots.
    var hasSlot = true
    var onCancel: () -> Void = {}
    let onMoved: () -> Void

    /// The cellar whose grid is shown, nil for the primary one. Opens directly on
    /// the bottle's own cellar so secondary cellars load in one round trip instead of two.
    @State private var cellarId: String?
    @State private var grid: CellarGrid?
    @State private var loadFailed = false
    @State private var mover = ErrorPresenter()

    init(
        wineId: String,
        wineName: String,
        currentRow: String,
        currentCol: Int,
        currentCellarId: String? = nil,
        hasSlot: Bool = true,
        onCancel: @escaping () -> Void = {},
        onMoved: @escaping () -> Void
    ) {
        self.wineId = wineId
        self.wineName = wineName
        self.currentRow = currentRow
        self.currentCol = currentCol
        self.currentCellarId = currentCellarId
        self.hasSlot = hasSlot
        self.onCancel = onCancel
        self.onMoved = onMoved
        // From a cellar without slots the bottle can only leave: another one opens.
        _cellarId = State(initialValue: hasSlot ? currentCellarId : nil)
    }

    var body: some View {
        Group {
            if let grid, !(grid.isOpen && grid.shownCellar(cellarId)?.isOpen == false) {
                let shown = grid.shownCellar(cellarId)
                BottleMovePage(
                    purpose: .place(
                        wine: .init(id: wineId, name: wineName, detail: movedDetail(in: grid)),
                        position: CellarPositionLabel.place(
                            SlotChoice.label(row: currentRow, col: currentCol),
                            hasSlot: hasSlot,
                            cellarId: currentCellarId,
                            cellars: grid.cellars.map { ($0.id, $0.name) }
                        ),
                        isHere: currentCellarId == nil || shown?.id == currentCellarId
                    ),
                    choices: grid.isOpen ? [] : SlotChoice.all(in: grid),
                    cellarName: shown?.displayName ?? String(localized: "Cave"),
                    cellars: grid.cellars,
                    selectedCellarId: $cellarId,
                    isOpenCellar: shown?.isOpen == true,
                    mover: mover,
                    onClose: onCancel,
                    onMoveToOpenCellar: { await move(toOpenCellar: shown?.id) },
                    onConfirm: { await move(to: $0, cellarId: shown?.id) }
                )
            } else if loadFailed {
                // Nothing shows, and a pull tries again.
                PullToRefreshSpace()
                    .pullToRefresh { await loadData() }
            } else {
                LoadingStateView(label: "Chargement de la cave...")
            }
        }
        .task(id: cellarId) { await loadData() }
    }

    private func movedDetail(in grid: CellarGrid) -> String? {
        grid.bottles.first { $0.wineId == wineId }.flatMap { SlotChoice.Bottle($0).detail }
    }

    private func loadData() async {
        do {
            // The grid is drawn at its configured size, not a fixed 6x8: a resized
            // cellar would otherwise hide the slots outside that default.
            grid = try await CellarAPI.grid(withSuggestion: false, cellarId: cellarId)
            loadFailed = false
        } catch let error as APIError where error.domainCode == "NOT_FOUND" && cellarId != nil {
            cellarId = nil
        } catch {
            if Task.isCancelled { return }
            _ = reportError(error)
            loadFailed = true
        }
    }

    private func move(to choice: SlotChoice, cellarId: String?) async {
        await mover.run {
            try await CellarAPI.move(
                wineId: wineId, rowLabel: choice.rowLabel, colLabel: choice.colLabel, cellarId: cellarId
            )
        } onSuccess: {
            onMoved()
        }
    }

    private func move(toOpenCellar cellarId: String?) async {
        guard let cellarId else { return }
        await mover.run {
            try await CellarAPI.move(wineId: wineId, toOpenCellar: cellarId)
        } onSuccess: {
            onMoved()
        }
    }
}

extension CellarGrid {
    /// The cellar this grid is of: the one asked for, or the primary.
    func shownCellar(_ id: String?) -> CellarSummary? {
        cellars.first { $0.id == id } ?? cellars.first(where: \.isPrimary)
    }
}

#Preview {
    BottleMoveView(
        wineId: "preview",
        wineName: "Château Margaux",
        currentRow: "A",
        currentCol: 1,
        onMoved: {}
    )
}
