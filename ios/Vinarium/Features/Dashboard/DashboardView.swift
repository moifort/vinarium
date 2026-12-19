import SwiftUI

struct DashboardView: View {
    @Binding var selectedTab: TabSelection
    /// Opens the wine list on the favorites.
    var showFavorites: Binding<Bool> = .constant(false)

    @State private var viewModel = DashboardViewModel()
    /// The wine page pushed, and what it opens straight onto.
    @State private var openedWine: OpenedWine?
    @State private var rebuyWine: RebuyWine?
    @State private var showSettings = false
    @State private var cellarSetup: DashboardCellar.Setup?
    @State private var showAdmin = false
    /// The hero's wine whose favourite is being added or taken off, once confirmed.
    @State private var favoriteCandidate: FeaturedWineCarousel.Item?
    @State private var favoriteError = ErrorPresenter()
    /// Whether the home has asked the server since it appeared: a task restarts
    /// each time the page reappears, on the way back from a wine's sheet too,
    /// which asks nothing unless the sheet changed something (`onRemoved`,
    /// `onUpdated`). 118 reads were spent on every return before.
    @State private var hasLoaded = false
    /// Set when a mutation landed while away from the home tab: returning to the
    /// home tab only refetches when something actually changed.
    @State private var needsReload = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isAdmin) private var isAdmin

    var body: some View {
        NavigationStack {
            Group {
                if let content = viewModel.pageContent {
                    DashboardPage(
                        content: content,
                        onFigureTapped: { figure in
                            switch figure {
                            case .bottles, .ready, .value: selectedTab = .cellar
                            case .favorites: openFavorites()
                            }
                        },
                        onWineTapped: {
                            WineDetailCache.shared.prefetch(id: $0)
                            openedWine = OpenedWine(id: $0)
                        },
                        onFavoriteTapped: { favoriteCandidate = $0 },
                        onRecentTapped: { selectedTab = .cellar },
                        onFavoritesTapped: { openFavorites() },
                        onSettingsTapped: { showSettings = true },
                        onConfigureCellar: { cellarSetup = $0 },
                        // The scan tab opens the add sheet and hands the selection back.
                        onScanTapped: { selectedTab = .scan },
                        onAdminTapped: isAdmin ? { showAdmin = true } : nil,
                        offers: viewModel.offers,
                        onRebuyTapped: { rebuyWine = $0 }
                    )
                } else if viewModel.error != nil {
                    // Nothing from last time and the load failed: nothing shows, and a
                    // pull tries again.
                    PullToRefreshSpace()
                } else {
                    LoadingStateView()
                }
            }
            .task(id: scenePhase == .active ? viewModel.offerRevision : nil) {
                guard scenePhase == .active else { return }
                await viewModel.refreshOffers()
            }
            .refreshable {
                needsReload = false
                await viewModel.load()
            }
            // Over last session's snapshot when the disk had one: the page shows at
            // once and settles on the server's figures when they arrive.
            .task {
                guard !hasLoaded else { return }
                hasLoaded = true
                needsReload = false
                await viewModel.load()
                // Left before the answer (a sheet pushed at once): ask again next time.
                if Task.isCancelled { hasLoaded = false }
            }
            // Coming back to the home tab asks nothing unless a mutation landed
            // while away (stack rule 10-ios, Change notices).
            .onChange(of: selectedTab) {
                if selectedTab == .home, needsReload {
                    needsReload = false
                    Task { await viewModel.load() }
                }
            }
            .pushesDetail(item: $openedWine) { opened in
                WineDetailView(
                    wineId: opened.id,
                    preview: viewModel.data?.sheetPreview(for: opened.id),
                    onRemoved: { reloadHome() },
                    onUpdated: { reloadHome() }
                )
            }
            .sheet(item: $rebuyWine) { wine in
                RebuySheet(wine: wine, offer: viewModel.offers[wine.id])
            }
            .onChange(of: viewModel.data?.rebuy) { _, wines in
                if let rebuyWine, wines?.contains(rebuyWine) != true { self.rebuyWine = nil }
            }
            .sheet(item: $favoriteCandidate) { wine in
                FavoriteConfirmationSheet(item: wine) {
                    await toggleFavorite(wine)
                }
                .errorAlert(favoriteError)
            }
            .sheet(isPresented: $showSettings) {
                SettingsHomeView()
            }
            .sheet(item: $cellarSetup, content: Self.setupSheet)
            .sheet(isPresented: $showAdmin) {
                NavigationStack {
                    AdminView()
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) {
                                    showAdmin = false
                                }
                            }
                        }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .vinariumDataDidReload)) { _ in
                reloadHome()
            }
            .onReceive(NotificationCenter.default.publisher(for: .vinariumDataDidChange)) { _ in
                if selectedTab == .home, openedWine == nil {
                    reloadHome()
                } else {
                    needsReload = true
                }
            }
        }
    }

    static func setupSheet(_ setup: DashboardCellar.Setup) -> some View {
        // The successful mutation already posts vinariumDataDidChange to refresh the dashboard.
        CellarReconfigureView(rows: setup.rows, cols: setup.cols, zones: setup.zones, cellarId: setup.id) { _ in }
    }

    /// Adds or takes off the favourite alone: the server merges the flag into the
    /// wine's note, so a tasting already there keeps its day, company and stars.
    private func toggleFavorite(_ wine: FeaturedWineCarousel.Item) async {
        let favorite = !wine.isFavorite
        await favoriteError.run {
            let saved = try await WineAPI.saveNotes(id: wine.id, tasting: TastingEntry(favorite: favorite))
            WineDetailCache.shared.updateDetail(saved)
            viewModel.markFavorite(id: wine.id, favorite)
        } onSuccess: {
            favoriteCandidate = nil
        }
    }

    private func reloadHome() {
        needsReload = false
        Task { await viewModel.load() }
    }

    private func openFavorites() {
        showFavorites.wrappedValue = true
        selectedTab = .wines
    }

    private struct OpenedWine: Identifiable {
        let id: String
    }
}

#Preview {
    @Previewable @State var selectedTab: TabSelection = .home
    DashboardView(selectedTab: $selectedTab)
}
