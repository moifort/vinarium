import SwiftUI

struct CellarPlacementView: View {
    let wineId: String
    let wineName: String
    var beverageType: BeverageType = .wine
    let wineColor: WineColor?
    let wineVintage: Int?
    /// A slot already chosen: the bottle goes there without asking. The grid only shows
    /// when the slot was taken meanwhile.
    var slot: SlotTarget? = nil
    /// The cellar the scan was opened from. Without slots, the bottle goes there without
    /// asking; the page only shows when that failed. With slots, it opens on that cellar.
    var cellar: CellarSummary? = nil
    var onCancel: () -> Void = {}
    /// Set while a batch is placed one bottle after another: the batch page
    /// shows instead, a tap places at once and "Plus tard" calls `onLater`.
    var progress: CellarPlacementPage.Progress? = nil
    var onLater: (() -> Void)? = nil
    let onPlaced: (BottlePlace) -> Void

    @State private var bottles: [CellarBottle] = []
    @State private var suggestedRow: String?
    @State private var suggestedCol: Int?
    @State private var rows = 6
    @State private var cols = 8
    @State private var isLoading = true
    @State private var error: String?
    @State private var isPlacing = false
    /// The slot or the cellar chosen beforehand did not take the bottle.
    @State private var slotRefused = false
    @State private var cellars: [CellarSummary] = []
    /// The slots loaded are those of a cellar that has none: never drawn as a grid.
    @State private var isLoadedOpen = false
    /// Opens on the cellar the cave tab was left on: the one the user is filling.
    @State private var cellarId: String? = CellarSelection.stored()

    private var suggestedPosition: String? {
        guard let row = suggestedRow, let col = suggestedCol else { return nil }
        return "\(row)\(col)"
    }

    /// The cellar shown, when it keeps no slots.
    private var openCellar: CellarSummary? {
        let shown = cellars.first { $0.id == cellarId } ?? cellars.first(where: \.isPrimary)
        return shown.flatMap { $0.isOpen ? $0 : nil }
    }

    var body: some View {
        Group {
            if let slot, !slotRefused {
                LoadingStateView(label: "Rangement en \(slot.label)…")
                    .task { await place(in: slot) }
            } else if let cellar, isGoingStraight {
                LoadingStateView(label: "Rangement dans \(cellar.displayName)…")
                    .task { await place(inOpen: cellar) }
            } else if isLoading || (isLoadedOpen && openCellar == nil && error == nil) {
                LoadingStateView(label: "Chargement de la cave...")
            } else if error != nil {
                // Nothing shows, and a pull tries again.
                PullToRefreshSpace()
                    .pullToRefresh { await loadData() }
                    // A way out: without it a failed grid leaves nothing to tap.
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel) { onCancel() }
                        }
                    }
            } else if let progress {
                BottlePlacementPage(
                    progress: progress,
                    wineName: wineName,
                    beverageType: beverageType,
                    wineColor: wineColor,
                    wineVintage: wineVintage,
                    groups: availableGroups,
                    suggestedPosition: suggestedPosition,
                    isPlacing: isPlacing,
                    openCellar: openCellar?.displayName,
                    cellars: cellars,
                    selectedCellarId: $cellarId,
                    onCancel: onCancel,
                    onLater: { onLater?() },
                    onPlaceInOpenCellar: placeInOpenCellar,
                    onPlace: { position in placeWine(position: position) }
                )
            } else {
                CellarPlacementPage(
                    wineName: wineName,
                    beverageType: beverageType,
                    wineColor: wineColor,
                    wineVintage: wineVintage,
                    groups: availableGroups,
                    suggestedPosition: suggestedPosition,
                    isPlacing: isPlacing,
                    openCellar: openCellar?.displayName,
                    cellars: cellars,
                    selectedCellarId: $cellarId,
                    onCancel: onCancel,
                    onPlaceInOpenCellar: placeInOpenCellar,
                    onPlaceConfirmed: { position in placeWine(position: position) }
                )
            }
        }
        .task(id: GridRequest(cellarId: cellarId, isWaiting: isGoingStraight)) {
            guard !isGoingStraight else { return }
            await loadData()
        }
    }

    /// Where the bottle goes is known: nothing to ask.
    private var isGoingStraight: Bool {
        !slotRefused && (slot != nil || cellar?.isOpen == true)
    }

    private var availableGroups: [CellarPlacementPage.Group] {
        let occupied = Set(bottles.map { $0.position })
        return (0..<rows).compactMap { rowIdx in
            let rowLetter = String(UnicodeScalar(65 + rowIdx)!)
            let free: [CellarPlacementPage.Position] = (1...cols).compactMap { col in
                let label = "\(rowLetter)\(col)"
                guard !occupied.contains(label) else { return nil }
                return .init(label: label)
            }
            guard !free.isEmpty else { return nil }
            return .init(row: rowLetter, positions: free)
        }
    }

    private func loadData() async {
        do {
            let grid: CellarGrid
            do {
                grid = try await CellarAPI.grid(withSuggestion: true, cellarId: cellarId)
            } catch let error as APIError where error.domainCode == "NOT_FOUND" && cellarId != nil {
                // The remembered cellar is gone: the primary one takes over.
                cellarId = nil
                return
            }
            cellars = grid.cellars
            bottles = grid.bottles.filter(\.hasSlot)
            isLoadedOpen = grid.isOpen
            suggestedRow = grid.suggestion?.row
            suggestedCol = grid.suggestion?.col
            rows = grid.rows
            cols = grid.cols
            error = nil
            isLoading = false
        } catch {
            self.error = reportError(error)
            isLoading = false
        }
    }

    /// What the grid is read again for.
    private struct GridRequest: Equatable {
        let cellarId: String?
        let isWaiting: Bool
    }

    private func place(in slot: SlotTarget) async {
        do {
            try await CellarAPI.place(
                wineId: wineId, rowLabel: slot.rowLabel, colLabel: slot.colLabel, cellarId: slot.cellarId
            )
            onPlaced(.slot(slot.position))
        } catch {
            _ = reportError(error)
            slotRefused = true
        }
    }

    private func place(inOpen cellar: CellarSummary) async {
        do {
            try await CellarAPI.place(wineId: wineId, inOpenCellar: cellar.id)
            onPlaced(.cellar(cellar.displayName))
        } catch {
            _ = reportError(error)
            slotRefused = true
        }
    }

    private func placeInOpenCellar() {
        guard let openCellar, !isPlacing else { return }
        isPlacing = true
        Task {
            do {
                try await CellarAPI.place(wineId: wineId, inOpenCellar: openCellar.id)
                onPlaced(.cellar(openCellar.displayName))
            } catch {
                self.error = reportError(error)
            }
            isPlacing = false
        }
    }

    private func placeWine(position: String) {
        let rowStr = String(position.prefix(1))
        let col = Int(position.dropFirst()) ?? 0
        isPlacing = true

        Task {
            do {
                try await CellarAPI.place(
                    wineId: wineId,
                    rowLabel: rowStr,
                    colLabel: col,
                    cellarId: cellarId
                )
                onPlaced(.slot(position))
            } catch {
                self.error = reportError(error)
            }
            isPlacing = false
        }
    }
}

#Preview {
    NavigationStack {
        CellarPlacementView(
            wineId: "1",
            wineName: "Château Margaux",
            wineColor: .red,
            wineVintage: 2018,
            onPlaced: { _ in }
        )
    }
}
