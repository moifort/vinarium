import SwiftUI

/// The home tab. Empty shelves and the movement journal are hidden independently.
struct DashboardPage: View {
    let content: Content
    var onFigureTapped: (HomeFigures.Figure) -> Void = { _ in }
    var onWineTapped: (String) -> Void = { _ in }
    /// The hero's heart: asks to add the wine to the favourites, or to take it off.
    var onFavoriteTapped: (FeaturedWineCarousel.Item) -> Void = { _ in }
    var onTastingsTapped: () -> Void = {}
    var onRecentTapped: () -> Void = {}
    var onFavoritesTapped: () -> Void = {}
    var onSettingsTapped: () -> Void = {}
    var onConfigureCellar: (DashboardCellar.Setup) -> Void = { _ in }
    /// Opens the add flow, as the Scanner tab does: the empty cellar's one button.
    var onScanTapped: () -> Void = {}
    /// Admin only: opens the metrics sheet. Nil hides the button for every other account.
    var onAdminTapped: (() -> Void)?

    /// Shiori's bar: the page's name on the left and round buttons on the right, over the
    /// page with no ground of its own. Out of sight as the page opens, sent away while
    /// scrolling down, called back at the very top and by scrolling up below the figures.
    @State private var bar = ScrollBarState(isCalled: false)
    /// Where the page stands, set once to open it under the bar.
    @State private var position = ScrollPosition()
    @State private var openedUnderBar = false
    // Optional: absent from page previews, present in the app through ContentView.
    @Environment(SearchPresenter.self) private var searchPresenter: SearchPresenter?

    /// How far the page is scrolled as it opens: the bar's height, so the page starts just
    /// under the status bar with the bar out of sight, as Shiori's home opens. Scrolled back
    /// to the very top, the page leaves the bar its room.
    static let openingOffset: CGFloat = 50
    /// How far past that the page scrolls before scrolling up calls the bar: above it, the bar
    /// would land over the figures.
    private static let figuresClearance: CGFloat = 70

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if content.isEmptyCellar {
                    EmptyCellarWelcome(onScanTapped: onScanTapped)
                        .padding(.top, 44)
                } else {
                    filled
                }
            }
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .top) {
                if content.isEmptyCellar {
                    HomeAmbience()
                        .frame(height: 760)
                        .padding(.horizontal, -60)
                        .offset(y: -280)
                }
            }
        }
        .scrollPosition($position)
        .onAppear {
            guard !openedUnderBar else { return }
            openedUnderBar = true
            position.scrollTo(y: Self.openingOffset)
        }
        .onScrollGeometryChange(for: ScrollRoom.self) { geometry in
            ScrollRoom(
                offset: geometry.contentOffset.y + geometry.contentInsets.top,
                room: geometry.contentSize.height + geometry.contentInsets.top
                    + geometry.contentInsets.bottom - geometry.containerSize.height
            )
        } action: { old, new in
            // A page too short to open under the bar keeps it in sight.
            guard new.room > Self.openingOffset else { return bar.call(true) }
            bar.follow(
                from: old.offset,
                to: new.offset,
                callingBackPast: Self.openingOffset + Self.figuresClearance
            )
        }
        .background(Color(.systemBackground))
        // The bar keeps the title for VoiceOver and the Back button, and draws its own on
        // the left, in Shiori's size.
        .navigationTitle("Accueil")
        .navigationBarTitleDisplayMode(.inline)
        // The bar stays clear over the page, as Shiori's does, the buttons on their own glass.
        .scrollEdgeEffectHidden(true, for: .top)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
            ToolbarItem(placement: .topBarLeading) {
                ScrollBarItem(bar: bar) { ScrollBarTitle(title: "Accueil") }
            }
            .sharedBackgroundVisibility(.hidden)
            if let onAdminTapped {
                ToolbarItem(placement: .topBarTrailing) {
                    ScrollBarItem(bar: bar) {
                        ScrollBarButton(title: "Admin", systemImage: "shield", action: onAdminTapped)
                            .accessibilityIdentifier("dashboard-admin-button")
                    }
                }
                .sharedBackgroundVisibility(.hidden)
            }
            // Round buttons, each on its own glass: the settings, then the search.
            ToolbarItem(placement: .topBarTrailing) {
                ScrollBarItem(bar: bar) {
                    ScrollBarButton(title: "Réglages", systemImage: "gearshape", action: onSettingsTapped)
                        .accessibilityIdentifier("dashboard-settings-button")
                }
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) {
                ScrollBarItem(bar: bar) {
                    ScrollBarButton(title: "Rechercher", systemImage: "magnifyingglass") {
                        searchPresenter?.present()
                    }
                    .accessibilityIdentifier("search-button")
                }
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }

    /// The page of a cellar with wines in it: the figures, the wines ready to open,
    /// tastings, cellar movements and favorites.
    @ViewBuilder
    private var filled: some View {
        // The figures head the page over the first wine's sky, drawn above the
        // painting that runs up under them.
        HomeFigures(figures: content.figures, onTapped: onFigureTapped)
            .padding(.top, 14)
            .zIndex(1)

        if !content.featured.isEmpty {
            FeaturedWineCarousel(items: content.featured, onOpen: onWineTapped, onFavorite: onFavoriteTapped)
                .padding(.top, 8)
        }

        if !content.cellars.isEmpty {
            HomeCellarSection(cellars: content.cellars, onConfigure: onConfigureCellar)
        }

        if !content.tastings.isEmpty {
            HomeWineList(
                title: "Dégustations récentes",
                items: content.tastings,
                corner: .rating,
                onSeeAll: onTastingsTapped,
                onOpen: onWineTapped,
                cardIdentifier: "recent-tasting"
            )
            .padding(.top, content.cellars.isEmpty ? 12 : 18)
        }

        if !content.recent.isEmpty {
            HomeCellarActivity(
                items: content.recent, onSeeAll: onRecentTapped, onOpen: onWineTapped
            )
            .padding(.top, content.tastings.isEmpty ? 18 : 24)
        }

        if !content.favorites.isEmpty {
            HomeWineList(
                title: "Mes favoris",
                items: content.favorites,
                corner: .price,
                onSeeAll: onFavoritesTapped,
                onOpen: onWineTapped,
                cardIdentifier: "favorite-wine-shelf"
            )
            .padding(.top, 24)
            .padding(.bottom, 8)
            .accessibilityIdentifier("dashboard-favorites-section")
        }
    }
}

/// How far the page is scrolled, and how far it can be.
private struct ScrollRoom: Equatable {
    let offset: CGFloat
    let room: CGFloat
}

extension DashboardPage {
    struct Content: Equatable {
        let figures: HomeFigures.Figures
        let cellars: [DashboardCellar]
        /// The wines ready to open, as cards.
        let featured: [FeaturedWineCarousel.Item]
        let tastings: [HomeWineList.Item]
        /// The latest moves in and out of the cellar, mixed.
        let recent: [HomeWineList.Item]
        let favorites: [HomeWineList.Item]
    }
}

extension DashboardPage.Content {
    /// Nothing in the cellar and nothing to show yet: no bottle, no move, no favorite.
    var isEmptyCellar: Bool {
        figures.bottleCount == 0 && featured.isEmpty && tastings.isEmpty && recent.isEmpty && favorites.isEmpty
    }

    /// The board's home screen, for the previews and the debug gallery.
    static let sample = DashboardPage.Content(
        figures: .init(bottleCount: 18, readyCount: 5, favoriteCount: 4, totalValue: 2434),
        cellars: DashboardCellar.samples,
        featured: [
            .init(id: "w1", color: .red, producer: "Château Margaux", name: "Pavillon Rouge", vintage: 2015, domain: "Château Margaux", urgent: false, drinkUntil: 2034, position: "B4", cellarRows: 5, cellarCols: 6, isFavorite: true, stock: 3, labelFamily: .chateau, appellation: "Margaux", region: "Bordeaux", country: "France"),
            .init(id: "w2", color: .white, producer: "Domaine Roulot", name: "Les Charmes", vintage: 2020, domain: "Domaine Roulot", urgent: false, drinkUntil: 2030, position: "C3", cellarRows: 5, cellarCols: 6, isFavorite: true, stock: 2, labelFamily: .burgundy, appellation: "Meursault", region: "Bourgogne", country: "France"),
            .init(id: "w4", color: .rosé, producer: "Domaine Tempier", name: "Bandol Rosé", vintage: 2023, domain: "Domaine Tempier", urgent: true, drinkUntil: 2027, position: "B1", cellarRows: 5, cellarCols: 6, stock: 2, labelFamily: .provence, appellation: "Bandol", region: "Provence", country: "France"),
            .init(id: "w6", color: .white, producer: "Weingut Dr. Loosen", name: "Wehlener Sonnenuhr", vintage: 2021, domain: "Weingut Dr. Loosen", urgent: false, drinkUntil: 2035, position: "F10", cellarName: "Cave du garage", hasMultipleCellars: true, cellarRows: 8, cellarCols: 12, stock: 1, labelFamily: .germany, appellation: "Mosel", region: "Mosel", country: "Deutschland"),
        ],
        tastings: [
            .init(id: "w2", wineId: "w2", color: .white, producer: "Domaine Roulot", name: "Les Charmes", vintage: 2020, labelFamily: .burgundy, date: .now, rating: 5, isFavorite: true),
            .init(id: "w4", wineId: "w4", color: .rosé, producer: "Domaine Tempier", name: "Bandol Rosé", vintage: 2023, labelFamily: .provence, date: .now.addingTimeInterval(-259200), rating: 4),
            .init(id: "w3", wineId: "w3", subtype: .sparkling, color: .white, producer: "Pierre Péters", name: "Blanc de Blancs", vintage: 2017, labelFamily: .champagne, date: .now.addingTimeInterval(-864000), isFavorite: true),
            .init(id: "w6", wineId: "w6", color: .white, producer: "Weingut Dr. Loosen", name: "Wehlener Sonnenuhr", vintage: 2021, labelFamily: .germany, date: .now.addingTimeInterval(-1728000)),
        ],
        recent: [
            .init(id: "m1", wineId: "w7", color: .red, producer: "Château Canon", name: "Château Canon", vintage: 2018, position: "B3", cellar: .init(id: "main", name: nil), labelFamily: .chateau, date: .now),
            .init(id: "m2", wineId: "w2", color: .white, producer: "Domaine Roulot", name: "Les Charmes", vintage: 2020, position: "A2", cellar: .init(id: "main", name: nil), hasLeftCellar: true, memberName: "Camille", labelFamily: .burgundy, date: .now),
            .init(id: "m3", wineId: "w3", subtype: .sparkling, color: .white, producer: "Pierre Péters", name: "Blanc de Blancs", vintage: 2017, position: "C4", cellar: .init(id: "garage", name: "Cave du garage"), memberName: "Louise", labelFamily: .champagne, date: .now.addingTimeInterval(-86400)),
        ],
        favorites: [
            .init(id: "f1", wineId: "w2", color: .white, producer: "Domaine Roulot", name: "Les Charmes", vintage: 2020, domain: "Domaine Roulot", position: "C3", labelFamily: .burgundy, price: 89),
            .init(id: "f2", wineId: "w5", color: .red, producer: "Château Latour", name: "Château Latour", vintage: 2016, caption: "Pauillac", position: "A1", labelFamily: .chateau, appellation: "Pauillac", price: 720),
            .init(id: "f3", wineId: "w1", color: .red, producer: "Château Margaux", name: "Pavillon Rouge", vintage: 2015, domain: "Château Margaux", position: "B4", labelFamily: .chateau, price: 145),
            .init(id: "f4", wineId: "w3", subtype: .sparkling, color: .white, producer: "Pierre Péters", name: "Blanc de Blancs", vintage: 2017, domain: "Pierre Péters", position: "E1", labelFamily: .champagne, price: 68),
        ]
    )

    /// A cellar with nothing in it yet.
    static let empty = DashboardPage.Content(
        figures: .init(bottleCount: 0, readyCount: 0, favoriteCount: 0, totalValue: 0),
        cellars: [.init(id: "main", name: nil, inventory: .init(capacity: 30))],
        featured: [],
        tastings: [],
        recent: [],
        favorites: []
    )
}

#Preview("With data") {
    NavigationStack {
        DashboardPage(content: .sample, onAdminTapped: {})
    }
}

#Preview("Empty") {
    NavigationStack {
        DashboardPage(content: .empty)
    }
}
