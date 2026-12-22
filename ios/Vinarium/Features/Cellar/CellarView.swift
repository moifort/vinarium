import SwiftUI

struct CellarView: View {
    @Binding var requestedCellarMode: CellarDisplayMode?
    var refreshTrigger: UUID? = UUID()
    /// The cellar on screen, nil across them all: what the add button scans for.
    var onCellarShown: (CellarSummary?) -> Void = { _ in }
    /// The empty cellar's button.
    var onScan: (CellarSummary) -> Void = { _ in }

    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    @State private var viewModel = CellarGridViewModel()
    @State private var cellarCreationShown = false
    @State private var premiumShown = false
    @State private var selectedWineId: String?
    /// The trigger last loaded for: a task restarts each time the cellar reappears,
    /// on the way back from a wine's sheet too, which asks nothing unless the
    /// sheet changed something (`onRemoved`, `onUpdated`).
    @State private var loadedTrigger: UUID?
    @State private var wineForConsumption: CellarRowItem?
    @State private var wineForGift: CellarRowItem?
    @State private var wineForRemovalChoice: CellarRowItem?
    @State private var sheetError = ErrorPresenter()
    /// The free slot tapped, what was chosen for it, and where its bottle landed.
    @State private var freeSlot: SlotTarget?
    @State private var slotChoice: SlotStep?
    @State private var filling: SlotTarget?
    @State private var scanning: SlotTarget?
    @State private var landed: CellarPage.Landing?

    private enum SlotStep {
        case scan(SlotTarget), move(SlotTarget)
    }

    var body: some View {
        NavigationStack {
            Group {
                // Once the cellars are known, keep the strip and search field mounted
                // even when a selection has no cached bottles.
                if !viewModel.hasContent && viewModel.cellars.isEmpty && viewModel.isLoading {
                    LoadingStateView()
                } else if !viewModel.hasContent, viewModel.cellars.isEmpty, viewModel.error != nil {
                    // Nothing from last time and the load failed: nothing shows, and a
                    // pull tries again.
                    PullToRefreshSpace()
                        .pullToRefresh { await viewModel.load() }
                } else {
                    CellarPage(
                        displayMode: $viewModel.displayMode,
                        cellars: viewModel.cellars,
                        selectedCellarId: $viewModel.selectedCellarId,
                        search: $viewModel.search,
                        filter: $viewModel.filter,
                        knowsFreeSlots: viewModel.knowsFreeSlots,
                        isLoading: !viewModel.hasContent && viewModel.isLoading,
                        loadFailed: !viewModel.hasContent && viewModel.error != nil,
                        movesForward: viewModel.movesForward,
                        landed: landed,
                        cards: viewModel.cards,
                        rails: viewModel.rails,
                        events: viewModel.mappedEvents,
                        cuveesHasMore: viewModel.cuveesHasMore && !viewModel.isLoading,
                        cuveesLoadMoreFailed: viewModel.cuveesLoadMoreFailed,
                        historyHasMore: viewModel.historyHasMore && !viewModel.isLoading,
                        historyLoadMoreFailed: viewModel.historyLoadMoreFailed
                    ) { action in
                        switch action {
                        case let .openWine(id), let .openEvent(id):
                            WineDetailCache.shared.prefetch(id: id)
                            selectedWineId = id
                        case let .takeOut(id):
                            wineForRemovalChoice = viewModel.rowItem(for: id)
                        case let .prefetchCuvees(after: key):
                            viewModel.prefetchCuveesIfNeeded(for: key)
                        case .loadMoreCuvees:
                            await viewModel.loadMoreCuvees()
                        case let .prefetchEvents(after: id):
                            viewModel.prefetchHistoryIfNeeded(for: id)
                        case .loadMoreEvents:
                            await viewModel.loadMoreHistory()
                        case .addCellar:
                            // A second cellar is Premium: the others meet the offer.
                            if subscriptions.isPremium == true {
                                cellarCreationShown = true
                            } else {
                                premiumShown = true
                            }
                        case let .openFreeSlot(target):
                            freeSlot = target
                        case let .scan(cellar):
                            onScan(cellar)
                        case .refresh:
                            await viewModel.load()
                        }
                    }
                }
            }
            .onChange(of: requestedCellarMode, initial: true) {
                guard let mode = requestedCellarMode else { return }
                viewModel.displayMode = mode
                requestedCellarMode = nil
            }
            .onChange(of: viewModel.shownCellar, initial: true) { _, cellar in onCellarShown(cellar) }
            // Over last session's snapshot when the disk had one: the bottles show at
            // once and move into place when the server answers.
            .task(id: refreshTrigger) {
                guard let refreshTrigger, loadedTrigger != refreshTrigger else { return }
                loadedTrigger = refreshTrigger
                await viewModel.load()
                // Left before the answer (a sheet pushed at once): ask again next time.
                if Task.isCancelled, loadedTrigger == refreshTrigger { loadedTrigger = nil }
            }
            // Flatten the upcoming rail cards ahead, genuinely paced to at most one per
            // frame, so neither scrolling the cave nor a swipe along a row stops to draw them.
            .task(id: CardsWarmup(ids: viewModel.cards.map(\.id), dark: colorScheme == .dark)) {
                await CaveRailCard.prewarm(
                    viewModel.cards,
                    colorScheme: colorScheme,
                    displayScale: displayScale,
                    skipScanned: HybridLabelStore.enabled
                )
            }
            .sheet(isPresented: $cellarCreationShown) {
                NewCellarView(
                    // Opens on the new cellar; switching reloads the list of cellars.
                    onCreated: { cellar in
                        viewModel.search = ""
                        viewModel.selectedCellarId = cellar.id
                    },
                    onPremiumRequired: {
                        cellarCreationShown = false
                        premiumShown = true
                    }
                )
            }
            .sheet(isPresented: $premiumShown) {
                PremiumSheet(trigger: .moreCellars)
            }
            // The next step opens once this sheet is gone: a cover and a sheet would fight it
            // on its way out.
            .sheet(item: $freeSlot, onDismiss: openSlotStep) { target in
                FreeSlotPage(label: target.label, cellarName: target.cellarName) { action in
                    switch action {
                    case .scan: slotChoice = .scan(target)
                    case .move: slotChoice = .move(target)
                    case .close: break
                    }
                    freeSlot = nil
                }
            }
            .sheet(item: $filling) { target in
                SlotFillView(target: target, onClose: { filling = nil }) { from in
                    filling = nil
                    land(target, String(localized: "Bouteille déplacée de \(from) en \(target.label)"))
                }
            }
            .fullScreenCover(item: $scanning) { target in
                ScanView(slot: target) { result in
                    scanning = nil
                    if case .addedToCellar = result {
                        // Placed elsewhere when the slot was taken meanwhile: the reload shows it.
                        land(target, String(localized: "Bouteille rangée en cave"))
                    }
                }
            }
            // Choice raised by the "take out" swipe: drink it or give it away.
            .confirmationDialog(
                "Sortir de la cave",
                isPresented: Binding(
                    get: { wineForRemovalChoice != nil },
                    set: { if !$0 { wineForRemovalChoice = nil } }
                ),
                titleVisibility: .visible,
                presenting: wineForRemovalChoice
            ) { item in
                Button("Consommer") { wineForConsumption = item }
                    .accessibilityIdentifier("choice-consume")
                Button("Offrir") { wineForGift = item }
                    .accessibilityIdentifier("choice-gift")
            } message: { item in
                Text(item.name)
            }
            .pushesDetail(item: Binding(
                get: { selectedWineId.map { WineIdWrapper(id: $0) } },
                set: { selectedWineId = $0?.id }
            )) { wrapper in
                WineDetailView(
                    wineId: wrapper.id,
                    // A bottle of the cave; a journal event names a wine it may not hold.
                    preview: viewModel.preview(for: wrapper.id),
                    onRemoved: { Task { await viewModel.load() } },
                    onUpdated: { Task { await viewModel.load() } }
                )
            }
            // Reload only after a successful mutation: cancelling a sheet must not
            // trigger a full refetch of the cellar.
            .sheet(item: $wineForConsumption) { item in
                let photos = CompanionPhotoCache()
                ConsumptionSheet { date, rating, notes, contacts in
                    await sheetError.run {
                        _ = try await CellarAPI.remove(
                            wineId: item.id,
                            consumedDate: GraphQLHelpers.formatISO8601(date),
                            rating: rating,
                            tastingNotes: notes,
                            contacts: contacts.isEmpty ? nil : contacts.names
                        )
                        if !contacts.isEmpty {
                            await photos.save(contacts.thumbnails, for: item.id)
                        }
                    } onSuccess: {
                        WineDetailCache.shared.remove(id: item.id)
                        wineForConsumption = nil
                        Task { await viewModel.load() }
                    }
                }
                .errorAlert(sheetError)
            }
            .sheet(item: $wineForGift) { item in
                GiftSheet { date, recipientName in
                    await sheetError.run {
                        _ = try await CellarAPI.gift(
                            wineId: item.id,
                            giftedDate: GraphQLHelpers.formatISO8601(date),
                            recipientName: recipientName
                        )
                    } onSuccess: {
                        WineDetailCache.shared.remove(id: item.id)
                        wineForGift = nil
                        Task { await viewModel.load() }
                    }
                }
                .errorAlert(sheetError)
            }
        }
    }

    private func openSlotStep() {
        guard let step = slotChoice else { return }
        slotChoice = nil
        switch step {
        case let .move(target): filling = target
        case let .scan(target):
            // Looking at a cellar without a plan: adding a bottle is the wall's offer.
            if subscriptions.isBrowsing {
                subscriptions.stopBrowsing()
            } else {
                scanning = target
            }
        }
    }

    /// Shows the cave again with the bottle where it was put, every slot around it.
    private func land(_ target: SlotTarget, _ message: String) {
        Task {
            viewModel.filter = .all
            await viewModel.load()
            let landing = CellarPage.Landing(position: target.position, message: message)
            landed = landing
            AccessibilityNotification.Announcement(message).post()
            try? await Task.sleep(for: .seconds(2.6))
            if landed == landing { landed = nil }
        }
    }
}

#Preview {
    CellarView(requestedCellarMode: .constant(nil))
        .environment(SubscriptionStore())
}

/// What the cave's card warm-up restarts on: the cards shown and the appearance.
private struct CardsWarmup: Equatable {
    let ids: [String]
    let dark: Bool
}
