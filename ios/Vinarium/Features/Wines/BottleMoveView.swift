import SwiftUI

/// Moves a bottle to another slot, a free one or one it trades with, in its cellar or
/// another of the household's.
struct BottleMoveView: View {
    let wineId: String
    let wineName: String
    let currentRow: String
    let currentCol: Int
    /// The cellar the bottle stands in.
    var currentCellarId: String? = nil
    var onCancel: () -> Void = {}
    /// Called with the slot the bottle now occupies: row label, column label.
    let onMoved: (String, Int) -> Void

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
        onCancel: @escaping () -> Void = {},
        onMoved: @escaping (String, Int) -> Void
    ) {
        self.wineId = wineId
        self.wineName = wineName
        self.currentRow = currentRow
        self.currentCol = currentCol
        self.currentCellarId = currentCellarId
        self.onCancel = onCancel
        self.onMoved = onMoved
        _cellarId = State(initialValue: currentCellarId)
    }

    var body: some View {
        Group {
            if let grid {
                let shown = grid.shownCellar(cellarId)
                BottleMovePage(
                    purpose: .place(
                        wine: .init(id: wineId, name: wineName, detail: movedDetail(in: grid)),
                        position: CellarPositionLabel.text(
                            SlotChoice.label(row: currentRow, col: currentCol),
                            cellarId: currentCellarId,
                            cellars: grid.cellars.map { ($0.id, $0.name) }
                        ),
                        isHere: currentCellarId == nil || shown?.id == currentCellarId
                    ),
                    choices: SlotChoice.all(in: grid),
                    cellarName: shown?.displayName ?? String(localized: "Cave"),
                    cellars: grid.cellars,
                    selectedCellarId: $cellarId,
                    mover: mover,
                    onClose: onCancel,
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
        SlotChoice.all(in: grid).first { $0.bottle?.id == wineId }?.bottle?.detail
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
            onMoved(choice.rowLabel, choice.colLabel)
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
        onMoved: { _, _ in }
    )
}
