import SwiftUI

/// Fills a free slot with a bottle already in one of the household's cellars.
struct SlotFillView: View {
    let target: SlotTarget
    let onClose: () -> Void
    /// Called with where the bottle came from, as the cave reads it.
    let onMoved: (_ from: String) -> Void

    /// The cellar the bottle is looked for in; opens on the slot's own.
    @State private var cellarId: String?
    @State private var grid: CellarGrid?
    @State private var loadFailed = false
    @State private var mover = ErrorPresenter()

    init(target: SlotTarget, onClose: @escaping () -> Void, onMoved: @escaping (_ from: String) -> Void) {
        self.target = target
        self.onClose = onClose
        self.onMoved = onMoved
        _cellarId = State(initialValue: target.cellarId)
    }

    var body: some View {
        Group {
            if let grid {
                let shown = grid.shownCellar(cellarId)
                let name = shown?.displayName ?? target.cellarName
                BottleMovePage(
                    purpose: .fill(label: target.label),
                    choices: SlotChoice.movable(in: grid, cellarName: name),
                    cellarName: name,
                    cellars: grid.cellars,
                    selectedCellarId: $cellarId,
                    isOpenCellar: grid.isOpen,
                    mover: mover,
                    onClose: onClose,
                    onConfirm: { await move($0) }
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

    private func loadData() async {
        do {
            grid = try await CellarAPI.grid(withSuggestion: false, cellarId: cellarId)
            loadFailed = false
        } catch {
            if Task.isCancelled { return }
            _ = reportError(error)
            loadFailed = true
        }
    }

    private func move(_ choice: SlotChoice) async {
        guard let bottle = choice.bottle else { return }
        await mover.run {
            // The cave may be shared: a slot filled since it was drawn would trade its
            // bottle without a word, so it is read again first.
            let current = try await CellarAPI.grid(withSuggestion: false, cellarId: target.cellarId)
            guard !current.bottles.contains(where: { $0.hasSlot && $0.position == target.position }) else {
                throw CellarError.slotTaken
            }
            try await CellarAPI.move(
                wineId: bottle.id, rowLabel: target.rowLabel, colLabel: target.colLabel, cellarId: target.cellarId
            )
        } onSuccess: {
            WineDetailCache.shared.remove(id: bottle.id)
            onMoved(choice.place.text)
        }
    }
}

#Preview {
    SlotFillView(
        target: SlotTarget(cellarId: "bas", cellarName: "Cave du bas", rowLabel: "A", colLabel: 3),
        onClose: {}, onMoved: { _ in }
    )
}
