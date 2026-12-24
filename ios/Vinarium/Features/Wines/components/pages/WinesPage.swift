import SwiftUI

struct WinesPage: View {
    let showcase: WinesShowcase?
    var portraits: [String: Data] = [:]
    var loadFailed = false
    let onAction: (Action) -> Void

    enum Action {
        /// The full list, which every tile, row and card opens unfiltered.
        case openList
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
                DrinksHeader(figures: showcase.figures, mainDrink: showcase.mainDrink)
                if !showcase.gifts.isEmpty || !showcase.ratings.isEmpty {
                    HStack(spacing: 13) {
                        if !showcase.gifts.isEmpty { GiftsTile(bottles: showcase.gifts, onTapped: openList) }
                        if !showcase.ratings.isEmpty { RatingsTile(levels: showcase.ratings, onTapped: openList) }
                    }
                }
                WineListLinks(onOpen: openList)
            }
            .padding(.horizontal, 20)

            if !showcase.kinds.isEmpty {
                shelf("Par type", spacing: 8) {
                    ForEach(showcase.kinds) { KindCard(kind: $0, onTapped: openList) }
                }
            }
            if !showcase.recommended.isEmpty {
                shelf("Conseillés", onSeeAll: openList) {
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
                    LandscapeColumns(cards: section.cards, onTapped: openList)
                }
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 32)
    }

    private func openList() { onAction(.openList) }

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
        VStack(alignment: .leading, spacing: 8) {
            HomeSectionHeader(title: title, onTapped: onSeeAll)
            ScrollView(.horizontal) {
                HStack(spacing: spacing) { cards() }
                    .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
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

#Preview("New account") {
    NavigationStack { WinesPage(showcase: WinesShowcase(), onAction: { _ in }) }
}
