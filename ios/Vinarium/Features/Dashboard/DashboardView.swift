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
                        onRecentTapped: { selectedTab = .cellar },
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
    }

    /// How many rows the home's short lists show; "Tout voir" opens the rest.
    private static let listLength = 3
    /// How many cards the carousel holds, the dots staying readable.
    private static let cardCount = 6

    private static func map(_ data: DashboardData) -> DashboardPage.Content {
        // The wines due soonest come first among the ready ones.
        let ready = data.readyToDrink.filter(\.urgent) + data.readyToDrink.filter { !$0.urgent }
        // The latest bottles put in, one row per wine.
        var seen = Set<String>()
        let entries = data.history.filter { $0.isEntry && seen.insert($0.wineId).inserted }
        return .init(
            figures: .init(
                bottleCount: data.bottleCount,
                readyCount: data.readyToDrinkCount,
                favoriteCount: data.favoriteCount,
                totalValue: data.totalValue
            ),
            featured: ready.prefix(cardCount).map { wine in
                .init(
                    id: wine.id,
                    beverageType: wine.beverageType,
                    subtype: wine.subtype,
                    color: wine.color,
                    producer: ProducerOverline.text(for: wine.producer, name: wine.name),
                    name: wine.name,
                    vintage: wine.vintage,
                    domain: ProducerOverline.domain(for: wine.producer, name: wine.name),
                    urgent: wine.urgent,
                    drinkUntil: wine.drinkUntil,
                    position: wine.position,
                    cellarName: wine.cellarName,
                    stock: wine.stock,
                    labelFamily: wine.labelFamily,
                    labelTraits: wine.labelTraits,
                    appellation: wine.appellation,
                    classification: wine.classification
                )
            },
            recent: entries.prefix(listLength).map { event in
                .init(
                    id: event.id,
                    wineId: event.wineId,
                    beverageType: event.wineBeverageType,
                    subtype: event.wineSubtype,
                    color: event.wineColor,
                    producer: ProducerOverline.text(for: event.producer, name: event.wineName),
                    name: event.wineName,
                    vintage: event.wineVintage,
                    domain: ProducerOverline.domain(for: event.producer, name: event.wineName),
                    position: event.position,
                    labelFamily: event.labelFamily,
                    labelTraits: event.labelTraits,
                    identifier: "recent-move-entry"
                )
            },
            favorites: data.favorites.prefix(listLength).map { favorite in
                .init(
                    id: favorite.id,
                    wineId: favorite.id,
                    beverageType: favorite.beverageType,
                    subtype: favorite.subtype,
                    color: favorite.color,
                    producer: ProducerOverline.text(for: favorite.producer, name: favorite.name),
                    name: favorite.name,
                    vintage: favorite.vintage,
                    domain: ProducerOverline.domain(for: favorite.producer, name: favorite.name),
                    position: (favorite.stock ?? 0) > 0 ? favorite.position : nil,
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
