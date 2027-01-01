import SwiftUI

struct WinesPage: View {
    let showcase: WinesShowcase?
    var portraits: [String: Data] = [:]
    var loadFailed = false
    let onAction: (Action) -> Void

    enum Action {
        /// The list, on what the tile, the row or the card named.
        case openList(WineListFilters)
        case openWine(WinesShowcase.Bottle)
    }

    var body: some View {
        Group {
            if let showcase {
                ScrollView { content(showcase) }
            } else if loadFailed {
                PullToRefreshSpace()
            } else {
                LoadingStateView()
            }
        }
        .navigationTitle("Alcools")
        .navigationBarTitleDisplayMode(.large)
        .searchToolbarButton()
    }

    private func content(_ showcase: WinesShowcase) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Group {
                if let best = showcase.best {
                    BestRatedHero(best: best) { open(best) }
                } else {
                    DrinksHeader(figures: showcase.figures, mainDrink: showcase.mainDrink)
                }
                if showcase.isEmpty {
                    WineListLinks(figures: showcase.figures, onOpen: openList)
                } else {
                    WineListShortcuts(figures: showcase.figures, onOpen: openList)
                }
                if !showcase.ratings.isEmpty {
                    HStack(spacing: 13) {
                        RatingsTile(levels: showcase.ratings) { openList(.init(sort: .rating)) }
                        if let price = showcase.goodPrice {
                            GoodPriceTile(price: price) { openList(.init(sort: .price)) }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)

            if !showcase.bargains.isEmpty {
                shelf("Bien notés, petit prix") {
                    ForEach(showcase.bargains) { bargain in
                        BargainCard(bargain: bargain) { onAction(.openWine(bargain.bottle)) }
                    }
                }
            }
            if !showcase.domains.isEmpty {
                section("Domaines préférés") {
                    BestDomains(domains: showcase.domains) { openList(.init(scope: .domain($0.name))) }
                        .padding(.horizontal, 20)
                }
            }
            if !showcase.gifts.isEmpty {
                GiftsTile(bottles: showcase.gifts) { openList(.init(scope: .gifts)) }
                    .padding(.horizontal, 20)
                    .padding(.top, showcase.domains.isEmpty ? 0 : 7)
            }
            if !showcase.kinds.isEmpty {
                shelf("Par type", spacing: 8) {
                    ForEach(showcase.kinds) { level in
                        KindCard(level: level) { openList(.init(kind: level.kind)) }
                    }
                }
            }
            if !showcase.recommended.isEmpty {
                shelf("Conseillés", onSeeAll: { openList(.wishes) }) {
                    ForEach(showcase.recommended) { advice in
                        AdviceCard(advice: advice, portrait: portraits[advice.id]) { onAction(.openWine(advice.bottle)) }
                            .shelfWidth(300, alone: showcase.recommended.count == 1)
                    }
                }
            }
            if !showcase.yearAgo.isEmpty {
                shelf("Il y a un an") {
                    ForEach(showcase.yearAgo) { memory in
                        MemoryCard(memory: memory) { onAction(.openWine(memory.bottle)) }
                            .shelfWidth(306, alone: showcase.yearAgo.count == 1)
                    }
                }
            }
            ForEach(showcase.sections) { section in
                shelf(title(of: section.drink)) {
                    LandscapeColumns(places: section.places) { openList(.init(scope: .card($0))) }
                }
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 32)
    }

    private func openList(_ filters: WineListFilters) { onAction(.openList(filters)) }

    private func open(_ best: WinesShowcase.Best) {
        switch best {
        case let .place(place, _): openList(.init(scope: .card(place.card)))
        case let .drink(bottle, _): onAction(.openWine(bottle))
        }
    }

    private func title(of drink: WinesShowcase.Drink) -> LocalizedStringKey {
        switch drink {
        case .wine: "Régions"
        case .beer: "Bières"
        case .spirit: "wines.spirits"
        }
    }

    private func shelf(
        _ title: LocalizedStringKey, spacing: CGFloat = 12, onSeeAll: (() -> Void)? = nil, @ViewBuilder cards: () -> some View
    ) -> some View {
        section(title, onSeeAll: onSeeAll) {
            ScrollView(.horizontal) {
                HStack(spacing: spacing) { cards() }
                    .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
        }
    }

    private func section(
        _ title: LocalizedStringKey, onSeeAll: (() -> Void)? = nil, @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HomeSectionHeader(title: title, onTapped: onSeeAll)
            content()
        }
        .padding(.top, 17)
    }
}

private extension View {
    /// A card alone on its shelf takes the page's width.
    @ViewBuilder
    func shelfWidth(_ width: CGFloat, alone: Bool) -> some View {
        if alone {
            containerRelativeFrame(.horizontal)
        } else {
            frame(width: width)
        }
    }
}

#Preview("Mostly wine") {
    NavigationStack { WinesPage(showcase: .preview, onAction: { _ in }) }
}

#Preview("Mostly beer") {
    NavigationStack { WinesPage(showcase: .previewBeer, onAction: { _ in }) }
}

#Preview("Mostly spirits") {
    NavigationStack { WinesPage(showcase: .previewSpirits, onAction: { _ in }) }
}

#Preview("Everything") {
    NavigationStack { WinesPage(showcase: .previewEverything, onAction: { _ in }) }
}

#Preview("Three drinks") {
    NavigationStack { WinesPage(showcase: .previewFew, onAction: { _ in }) }
}

#Preview("New account") {
    NavigationStack { WinesPage(showcase: WinesShowcase(), onAction: { _ in }) }
}
