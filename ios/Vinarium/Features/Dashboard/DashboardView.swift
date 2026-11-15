import SwiftUI

struct DashboardView: View {
    @Binding var selectedTab: TabSelection
    /// Opens the wine list on the favorites.
    var showFavorites: Binding<Bool> = .constant(false)

    @State private var viewModel = DashboardViewModel()
    /// The wine page pushed, and what it opens straight onto.
    @State private var openedWine: OpenedWine?
    @State private var showSettings = false
    @State private var showAdmin = false
    /// Whether the home has asked the server since it appeared: a task restarts
    /// each time the page reappears, on the way back from a wine's sheet too,
    /// which asks nothing unless the sheet changed something (`onRemoved`,
    /// `onUpdated`). 118 reads were spent on every return before.
    @State private var hasLoaded = false
    @Environment(\.isAdmin) private var isAdmin

    var body: some View {
        NavigationStack {
            Group {
                if let data = viewModel.data {
                    DashboardPage(
                        content: Self.map(data),
                        onFigureTapped: { figure in
                            switch figure {
                            case .bottles, .ready, .value: selectedTab = .cellar
                            case .favorites: openFavorites()
                            }
                        },
                        onWineTapped: { openedWine = OpenedWine(id: $0) },
                        onRemoveTapped: { openedWine = OpenedWine(id: $0, action: .remove) },
                        onFavoriteTapped: { openedWine = OpenedWine(id: $0, action: .favorite) },
                        onMoveTapped: { openedWine = OpenedWine(id: $0, action: .move) },
                        onRecentTapped: { selectedTab = .cellar },
                        onReadyTapped: { selectedTab = .cellar },
                        onFavoritesTapped: { openFavorites() },
                        onSettingsTapped: { showSettings = true },
                        // The scan tab opens the add sheet and hands the selection back.
                        onScanTapped: { selectedTab = .scan },
                        onAdminTapped: isAdmin ? { showAdmin = true } : nil
                    )
                } else if viewModel.error != nil {
                    // Nothing from last time and the load failed: nothing shows, and a
                    // pull tries again.
                    PullToRefreshSpace()
                } else {
                    LoadingStateView()
                }
            }
            .refreshable { await viewModel.load() }
            // Over last session's snapshot when the disk had one: the page shows at
            // once and settles on the server's figures when they arrive.
            .task {
                guard !hasLoaded else { return }
                hasLoaded = true
                await viewModel.load()
                // Left before the answer (a sheet pushed at once): ask again next time.
                if Task.isCancelled { hasLoaded = false }
            }
            // The view stays alive inside the TabView: without this, coming back to the
            // home tab after a scan or a mutation would show stale stats.
            .onChange(of: selectedTab) {
                if selectedTab == .home {
                    Task { await viewModel.load() }
                }
            }
            .pushesDetail(item: $openedWine) { opened in
                WineDetailView(
                    wineId: opened.id,
                    preview: viewModel.data?.sheetPreview(for: opened.id),
                    initialAction: opened.action,
                    onRemoved: { Task { await viewModel.load() } },
                    onUpdated: { Task { await viewModel.load() } }
                )
            }
            .sheet(isPresented: $showSettings) {
                SettingsHomeView()
            }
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
                Task { await viewModel.load() }
            }
        }
    }

    private func openFavorites() {
        showFavorites.wrappedValue = true
        selectedTab = .wines
    }

    private struct OpenedWine: Identifiable {
        let id: String
        var action: WineDetailView.InitialAction?
    }

    private static func map(_ data: DashboardData) -> DashboardPage.Content {
        // The wines due soonest open the page in large; with none due, the first
        // ready one does. The rest stand on the shelf below.
        let urgent = data.readyToDrink.filter(\.urgent)
        let featured = urgent.isEmpty ? Array(data.readyToDrink.prefix(1)) : urgent
        let featuredIds = Set(featured.map(\.id))
        // The shelf holds the ready wines the carousel leaves out. When the carousel
        // takes them all (every wine sent is due soon, or only one is ready), the
        // shelf shows them all again rather than vanishing.
        let others = data.readyToDrink.filter { !featuredIds.contains($0.id) }
        let shelf = others.isEmpty ? data.readyToDrink : others
        return .init(
            figures: .init(
                bottleCount: data.bottleCount,
                readyCount: data.readyToDrinkCount,
                favoriteCount: data.favoriteCount,
                totalValue: data.totalValue
            ),
            featured: featured.map { wine in
                .init(
                    id: wine.id,
                    beverageType: wine.beverageType,
                    subtype: wine.subtype,
                    color: wine.color,
                    producer: ProducerOverline.text(for: wine.producer, name: wine.name),
                    name: wine.name,
                    vintage: wine.vintage,
                    domain: ProducerOverline.domain(for: wine.producer, name: wine.name),
                    isFavorite: wine.isFavorite,
                    urgent: wine.urgent,
                    drinkFrom: wine.drinkFrom,
                    drinkUntil: wine.drinkUntil,
                    position: wine.position,
                    cellarName: wine.cellarName,
                    stock: wine.stock,
                    price: wine.estimatedPrice,
                    labelFamily: wine.labelFamily,
                    labelTraits: wine.labelTraits,
                    appellation: wine.appellation,
                    classification: wine.classification
                )
            },
            moves: data.history.map { event in
                .init(
                    id: event.id,
                    wineId: event.wineId,
                    isEntry: event.isEntry,
                    beverageType: event.wineBeverageType,
                    subtype: event.wineSubtype,
                    color: event.wineColor,
                    producer: ProducerOverline.text(for: event.producer, name: event.wineName),
                    name: event.wineName,
                    vintage: event.wineVintage,
                    position: event.position,
                    date: event.date,
                    domain: ProducerOverline.domain(for: event.producer, name: event.wineName),
                    price: event.price,
                    memberName: event.memberName,
                    labelFamily: event.labelFamily,
                    labelTraits: event.labelTraits
                )
            },
            ready: shelf.map { wine in
                .init(
                    id: wine.id,
                    beverageType: wine.beverageType,
                    subtype: wine.subtype,
                    color: wine.color,
                    producer: ProducerOverline.text(for: wine.producer, name: wine.name),
                    name: wine.name,
                    vintage: wine.vintage,
                    facts: .init(
                        place: wine.position,
                        drinkUntil: wine.drinkUntil,
                        stock: wine.stock,
                        price: wine.estimatedPrice
                    ),
                    labelFamily: wine.labelFamily,
                    labelTraits: wine.labelTraits,
                    appellation: wine.appellation,
                    classification: wine.classification
                )
            },
            favorites: data.favorites.map { favorite in
                .init(
                    id: favorite.id,
                    beverageType: favorite.beverageType,
                    subtype: favorite.subtype,
                    color: favorite.color,
                    producer: ProducerOverline.text(for: favorite.producer, name: favorite.name),
                    name: favorite.name,
                    vintage: favorite.vintage,
                    facts: .init(
                        place: favorite.position,
                        drinkUntil: favorite.drinkUntil,
                        stock: favorite.stock,
                        price: favorite.estimatedPrice
                    ),
                    labelFamily: favorite.labelFamily,
                    labelTraits: favorite.labelTraits,
                    appellation: favorite.appellation,
                    classification: favorite.classification
                )
            }
        )
    }
}

#Preview {
    @Previewable @State var selectedTab: TabSelection = .home
    DashboardView(selectedTab: $selectedTab)
}
