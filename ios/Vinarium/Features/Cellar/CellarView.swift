import SwiftUI

struct CellarView: View {
    var refreshTrigger: UUID = UUID()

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

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.cuvees.isEmpty && viewModel.search.isEmpty {
                    LoadingStateView()
                } else if viewModel.error != nil, viewModel.cuvees.isEmpty, viewModel.search.isEmpty {
                    // Nothing from last time and the load failed: nothing shows, and a
                    // pull tries again.
                    PullToRefreshSpace()
                        .refreshable { await viewModel.load() }
                } else {
                    CellarPage(
                        displayMode: $viewModel.displayMode,
                        cellars: viewModel.cellars,
                        selectedCellarId: $viewModel.selectedCellarId,
                        search: $viewModel.search,
                        cards: viewModel.cards,
                        events: viewModel.mappedEvents,
                        cuveesHasMore: viewModel.cuveesHasMore,
                        cuveesLoadMoreFailed: viewModel.cuveesLoadMoreFailed,
                        historyHasMore: viewModel.historyHasMore,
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
                        case .refresh:
                            await viewModel.load()
                        }
                    }
                }
            }
            // Over last session's snapshot when the disk had one: the bottles show at
            // once and move into place when the server answers.
            .task(id: refreshTrigger) {
                guard loadedTrigger != refreshTrigger else { return }
                loadedTrigger = refreshTrigger
                await viewModel.load()
                // Left before the answer (a sheet pushed at once): ask again next time.
                if Task.isCancelled { loadedTrigger = nil }
            }
            // Flatten the rail cards ahead, one per frame, so neither scrolling the cave
            // nor a swipe along a row stops to draw the cards it brings in.
            .task(id: CardsWarmup(ids: viewModel.cards.map(\.id), dark: colorScheme == .dark)) {
                await CaveRailCard.prewarm(
                    viewModel.cards.map(\.artwork), colorScheme: colorScheme, displayScale: displayScale
                )
            }
            .sheet(isPresented: $cellarCreationShown) {
                NewCellarView(
                    // Opens on the new cellar; switching reloads the list of cellars.
                    onCreated: { viewModel.selectedCellarId = $0.id },
                    onPremiumRequired: {
                        cellarCreationShown = false
                        premiumShown = true
                    }
                )
            }
            .sheet(isPresented: $premiumShown) {
                PremiumSheet(trigger: .moreCellars)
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
}

#Preview {
    CellarView()
        .environment(SubscriptionStore())
}

/// What the cave's card warm-up restarts on: the cards shown and the appearance.
private struct CardsWarmup: Equatable {
    let ids: [String]
    let dark: Bool
}
