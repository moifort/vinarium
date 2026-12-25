import SwiftUI

/// Recent tastings and favorites share a shelf. Only the subtitle and tag change.
struct HomeWineList: View {
    let title: LocalizedStringKey
    let items: [Item]
    let corner: Corner
    var onSeeAll: (() -> Void)?
    var onOpen: (String) -> Void
    /// Automation identifier for the cards on this shelf.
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
                item: item, title: item.name,
                subtitle: corner == .rating ? item.tastingSubtitle : item.vintageFirstSubtitle,
                spokenSubtitle: corner == .rating ? item.spokenTastingSubtitle : nil,
                tag: tag(item), titleLines: 1, aspectRatio: Self.aspectRatio
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(cardIdentifier)
    }

    private func tag(_ item: Item) -> HomeWineCard.Tag? {
        switch corner {
        case .price:
            return item.priceTag.map { .price($0) }
        case .rating:
            if item.isFavorite { return .favorite }
            return item.rating.map { .rating($0) }
        }
    }

    /// What the cards' corner says.
    enum Corner {
        /// The bottle's price, in red.
        case price
        case rating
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
        /// The cellar to name before the slot, nil when the slot says enough. A cellar
        /// without slots keeps its own here, for the color of its tag.
        var cellar: MovementCellar? = nil
        var hasLeftCellar = false
        /// The household member behind a cellar move, nil when it was you.
        var memberName: String? = nil
        var labelFamily: BottleArtwork.LabelFamily? = nil
        var labelTraits: BottleArtwork.LabelTraits? = nil
        var appellation: String? = nil
        var classification: String? = nil
        /// What one bottle is worth, in euros, for the favourites' tag.
        var price: Double? = nil
        var date: Date? = nil
        var rating: Int? = nil
        var isFavorite = false

        var dateLabel: String? { day(today: String(localized: "Auj."), month: .abbreviated) }

        /// The date read out, nothing abbreviated.
        var spokenDate: String? { day(today: String(localized: "Aujourd’hui"), month: .wide) }

        private func day(today: String, month: Date.FormatStyle.Symbol.Month) -> String? {
            guard let date else { return nil }
            let calendar = Calendar.autoupdatingCurrent
            if calendar.isDateInToday(date) { return today }
            if calendar.isDateInYesterday(date) { return String(localized: "Hier") }
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: .now).day
            if let days, (2...6).contains(days) {
                return date.formatted(.dateTime.weekday(.wide)).localizedCapitalized
            }
            let format = Date.FormatStyle.dateTime.day().month(month)
            return date.compact(calendar.isDate(date, equalTo: .now, toGranularity: .year) ? format : format.year())
        }

        var tastingSubtitle: String? { tastingSubtitle(on: dateLabel) }
        var spokenTastingSubtitle: String? { tastingSubtitle(on: spokenDate) }

        private func tastingSubtitle(on day: String?) -> String? {
            let parts = [vintage.map { String($0) }, day].compactMap { $0 }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }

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
        var priceTag: String? { Self.priceTag(price) }

        static func priceTag(_ price: Double?) -> String? {
            guard let price, price.isFinite, price > 0 else { return nil }
            return Money.formattedFromEur(price, fractionLength: 0)
        }
    }
}

#Preview {
    ScrollView {
        VStack(alignment: .leading, spacing: 24) {
            HomeWineList(
                title: "Dégustations récentes", items: DashboardPage.Content.sample.tastings, corner: .rating,
                onSeeAll: {}, onOpen: { _ in }
            )
            HomeWineList(
                title: "Mes favoris", items: DashboardPage.Content.sample.favorites, corner: .price,
                onSeeAll: {}, onOpen: { _ in }
            )
        }
    }
}
