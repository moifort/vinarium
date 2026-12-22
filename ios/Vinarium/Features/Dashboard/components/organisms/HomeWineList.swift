import SwiftUI

/// A home shelf scrolled sideways: the wines on narrow cards as tall as the square
/// "À racheter" ones, two to a screen and a third at the edge. The corner says the price
/// (favorites) or the slot, the way out or the scan (recent activity). The page leaves it out when empty.
struct HomeWineList: View {
    let title: LocalizedStringKey
    let items: [Item]
    let corner: Corner
    var onSeeAll: (() -> Void)?
    var onOpen: (String) -> Void
    /// For the interface tests, on each card whose item names none.
    var cardIdentifier = "home-wine-card"

    /// Width over height: the "À racheter" square, narrowed.
    private static let aspectRatio: CGFloat = 0.8
    private static let spacing: CGFloat = 13

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HomeSectionHeader(title: title, onTapped: onSeeAll)
            if typeSize.isAccessibilitySize {
                VStack(spacing: Self.spacing) {
                    ForEach(items) { item in card(item) }
                }
                .padding(.horizontal, 20)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: Self.spacing) {
                        ForEach(items) { item in
                            // As tall as a square "À racheter" card, two to a screen.
                            card(item)
                                .containerRelativeFrame(.horizontal) { length, _ in
                                    (length - Self.spacing) / 2 * Self.aspectRatio
                                }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, 20, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
            }
        }
    }

    private func card(_ item: Item) -> some View {
        Button { onOpen(item.wineId) } label: {
            HomeWineCard(
                item: item, title: item.name, subtitle: item.vintageFirstSubtitle, tag: tag(item),
                titleLines: 1, aspectRatio: Self.aspectRatio
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(item.identifier ?? cardIdentifier)
    }

    private func tag(_ item: Item) -> HomeWineCard.Tag? {
        switch corner {
        case .price:
            return item.priceTag.map { .price($0) }
        case .slot:
            if item.isScan { return .scan }
            if item.hasLeftCellar { return .exit }
            guard let position = item.position, !position.isEmpty else { return nil }
            return .slot(position)
        }
    }

    /// What the cards' corner says.
    enum Corner {
        /// The bottle's price, in red.
        case price
        /// The slot the bottle came into, an arrow out once it left, or the
        /// viewfinder for a wine only scanned.
        case slot
    }
}

extension HomeWineList {
    struct Item: Identifiable, Equatable {
        /// The row's own id: a wine may come back in one list.
        let id: String
        let wineId: String
        var beverageType: BeverageType = .wine
        var subtype: BeverageSubtype? = nil
        let color: WineColor?
        /// The producer the bottle's label carries.
        let producer: String?
        let name: String
        let vintage: Int?
        /// The domain under the name, nil when the name is the domain itself.
        var domain: String? = nil
        /// The one line under a favourite's name, when it differs from the domain.
        var caption: String? = nil
        /// The slot, nil when the wine is out of the cellar.
        var position: BottlePlace? = nil
        /// The row tells of a bottle taken out of the cellar: the corner says so in place of the slot.
        var hasLeftCellar = false
        /// The wine was scanned without a bottle placed: the corner shows the viewfinder.
        var isScan = false
        var labelFamily: BottleArtwork.LabelFamily? = nil
        var labelTraits: BottleArtwork.LabelTraits? = nil
        var appellation: String? = nil
        var classification: String? = nil
        /// What one bottle is worth, in euros, for the favourites' tag.
        var price: Double? = nil
        /// For the interface tests: what kind of row it is.
        var identifier: String? = nil

        var style: BottleArtwork.Style {
            .of(id: wineId, beverageType: beverageType, subtype: subtype, color: color, family: labelFamily, traits: labelTraits, vintage: vintage)
        }

        var tint: WineTint { WineTint(beverageType: beverageType, subtype: subtype, color: color) }

        var subtitle: String? {
            let parts = [caption ?? domain, vintage.map { String($0) }].compactMap(\.self)
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }

        /// The favourites' line: the vintage first, then the domain or the caption.
        var vintageFirstSubtitle: String? {
            let parts = [vintage.map { String($0) }, caption ?? domain].compactMap(\.self)
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }

        /// The price on the tag, nil when the wine has none.
        var priceTag: String? {
            guard let price, price.isFinite, price > 0 else { return nil }
            return Money.formattedFromEur(price, fractionLength: 0)
        }
    }
}

#Preview {
    ScrollView {
        VStack(alignment: .leading, spacing: 24) {
            HomeWineList(
                title: "Activités récentes", items: DashboardPage.Content.sample.recent, corner: .slot,
                onSeeAll: {}, onOpen: { _ in }
            )
            HomeWineList(
                title: "Mes favoris", items: DashboardPage.Content.sample.favorites, corner: .price,
                onSeeAll: {}, onOpen: { _ in }
            )
        }
    }
}
