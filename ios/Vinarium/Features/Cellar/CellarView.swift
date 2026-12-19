import SwiftUI

struct CellarView: View {
    var refreshTrigger: UUID = UUID()

    @Environment(SubscriptionStore.self) private var subscriptions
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
                if viewModel.isLoading && viewModel.bottles.isEmpty {
                    LoadingStateView()
                } else if viewModel.error != nil, viewModel.bottles.isEmpty {
                    // Nothing from last time and the load failed: nothing shows, and a
                    // pull tries again.
                    PullToRefreshSpace()
                        .refreshable { await viewModel.load() }
                } else {
                    CellarPage(
                        displayMode: $viewModel.displayMode,
                        cellars: viewModel.cellars,
                        selectedCellarId: $viewModel.selectedCellarId,
                        groups: viewModel.mappedGroups,
                        events: viewModel.mappedEvents,
                        bottlesHasMore: viewModel.bottlesHasMore,
                        bottlesLoadMoreFailed: viewModel.bottlesLoadMoreFailed,
                        historyHasMore: viewModel.historyHasMore,
                        historyLoadMoreFailed: viewModel.historyLoadMoreFailed,
                        onBottleTapped: {
                            WineDetailCache.shared.prefetch(id: $0)
                            selectedWineId = $0
                        },
                        onRemoveRequested: { wineId in
                            wineForRemovalChoice = viewModel.groupedRows
                                .flatMap(\.items)
                                .first { $0.id == wineId }
                        },
                        onEventTapped: {
                            WineDetailCache.shared.prefetch(id: $0)
                            selectedWineId = $0
                        },
                        onRefresh: { await viewModel.load() },
                        onBottlesPrefetch: { viewModel.prefetchBottlesIfNeeded(for: $0) },
                        onBottlesLoadMore: { await viewModel.loadMoreBottles() },
                        onHistoryPrefetch: { viewModel.prefetchHistoryIfNeeded(for: $0) },
                        onHistoryLoadMore: { await viewModel.loadMoreHistory() },
                        onAddCellar: {
                            // A second cellar is Premium: the others meet the offer.
                            if subscriptions.isPremium == true {
                                cellarCreationShown = true
                            } else {
                                premiumShown = true
                            }
                        }
                    )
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
                    // A bottle of the grid; a journal event names a wine it may not hold.
                    preview: viewModel.bottles.first { $0.wineId == wrapper.id }.map(WineSheetPreview.init(bottle:)),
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
