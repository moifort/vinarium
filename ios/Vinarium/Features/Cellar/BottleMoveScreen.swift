import SwiftUI

/// Moves a bottle to another slot or cellar, or fills a free slot with a bottle already in
/// one of the household's cellars, on one page.
struct BottleMoveScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel: BottleMoveViewModel

    private let onScan: (() -> Void)?
    private let onClose: () -> Void
    private let onMoved: (BottleMove) -> Void

    init(
        purpose: BottleMoveViewModel.Purpose,
        cellars: [CellarSummary] = [],
        initialCellarId: String? = nil,
        client: BottleMoveClient = .live,
        undoDelay: Duration = .milliseconds(1800),
        onScan: (() -> Void)? = nil,
        onClose: @escaping () -> Void = {},
        onMoved: @escaping (BottleMove) -> Void = { _ in }
    ) {
        _viewModel = State(
            initialValue: BottleMoveViewModel(
                purpose: purpose, cellars: cellars, initialCellarId: initialCellarId,
                client: client, undoDelay: undoDelay
            )
        )
        self.onScan = onScan
        self.onClose = onClose
        self.onMoved = onMoved
    }

    var body: some View {
        BottleMovePage(
            content: content,
            freeOnly: $viewModel.freeOnly,
            search: $viewModel.search,
            isSearching: $viewModel.isSearching,
            onAction: handle
        )
        .task(id: viewModel.cellarId) { await viewModel.load() }
        .onChange(of: viewModel.phase) { _, phase in
            guard case let .finished(move) = phase else { return }
            WineDetailCache.shared.remove(id: move.bottle.id)
            if let traded = move.traded { WineDetailCache.shared.remove(id: traded.id) }
            onMoved(move)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { viewModel.writeNow() }
        }
        .onDisappear { viewModel.writeNow() }
        .errorAlert(viewModel.errors)
    }

    private var content: BottleMovePage.Content {
        let shown = viewModel.shownCellar
        let isFilling = viewModel.target != nil
        let isOpen = viewModel.grid?.cellar.isOpen == true
        let focusPlace = viewModel.target ?? viewModel.origin
        return BottleMovePage.Content(
            cellars: viewModel.cellars,
            cellar: shown,
            route: viewModel.route,
            grid: viewModel.grid,
            rows: viewModel.rows,
            kinds: isOpen ? viewModel.grid?.looseKinds(search: viewModel.search) ?? [] : [],
            cases: isFilling && !isOpen ? viewModel.grid?.looseWines(search: viewModel.search) ?? [] : [],
            ringedBottleId: viewModel.ringedBottleId,
            focus: focusPlace?.cellarId == shown?.id ? focusPlace?.slot : nil,
            isFilling: isFilling,
            target: viewModel.target?.cellarId == shown?.id ? viewModel.target?.slot : nil,
            canStore: viewModel.phase == .choosing && !isFilling && shown?.isOpen == true
                && viewModel.origin?.cellarId != shown?.id,
            state: headerState,
            flight: viewModel.flight,
            taken: taken,
            loadFailed: viewModel.loadFailed
        )
    }

    private var headerState: MoveHeader.State {
        switch viewModel.phase {
        case .choosing, .returning: .choosing
        case .moved: .undoable(viewModel.undoDelay)
        case .writing, .finished: .writing
        }
    }

    private var taken: BottleMovePage.Content.Taken? {
        guard let move = viewModel.taken, move.to.cellarId == viewModel.shownCellar?.id,
              let slot = move.to.slot, let bottle = move.traded else { return nil }
        return .init(slot: slot, title: bottle.look.title, subtitle: bottle.look.subtitle)
    }

    private func handle(_ action: BottleMovePage.Action) {
        switch action {
        case let .show(cellarId): viewModel.show(cellarId)
        case let .tap(slot): viewModel.tap(slot)
        case let .take(bottle): viewModel.take(bottle)
        case .store: viewModel.store()
        case .undo: viewModel.undo()
        case .exchange: viewModel.exchange()
        case .dismissTaken: viewModel.dismissTaken()
        case .scan: onScan?()
        case .retry: Task { await viewModel.load() }
        case .close: onClose()
        }
    }
}

#Preview("Move bottle") {
    Color.clear.sheet(isPresented: .constant(true)) {
        BottleMoveScreen(
            purpose: .place(MoveGrid.previewBottle, from: MovePlace(cellarId: "bas", slot: GridSlot(row: 0, col: 0))),
            cellars: [CellarSummary.previews[0]],
            client: .preview
        )
    }
}

#Preview("Fill free slot") {
    Color.clear.sheet(isPresented: .constant(true)) {
        BottleMoveScreen(
            purpose: .fill(SlotTarget(cellarId: "bas", cellarName: "Cave du bas", rowLabel: "C", colLabel: 1)),
            cellars: MoveGrid.previewCellars,
            client: .preview
        )
    }
}
