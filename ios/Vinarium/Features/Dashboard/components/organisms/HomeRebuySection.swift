import SwiftUI

struct HomeRebuySection: View {
    let wines: [RebuyWine]
    let offers: [String: RebuyOffer]
    let onOpen: (RebuyWine) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HomeSectionHeader(title: "À racheter")
            if typeSize.isAccessibilitySize || wines.count == 1 {
                VStack(spacing: 13) {
                    ForEach(wines) { wine in card(wine) }
                }
                .padding(.horizontal, 20)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 13) {
                        ForEach(wines) { wine in
                            card(wine)
                                .containerRelativeFrame(.horizontal, count: 2, spacing: 13)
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

    private func card(_ wine: RebuyWine) -> some View {
        Button {
            onOpen(wine)
        } label: {
            HomeWineCard(
                item: wine.item, title: wine.title, subtitle: wine.item.subtitle,
                tag: (offers[wine.id]?.price(locale: locale) ?? wine.savedPrice).map { .price($0) } ?? .label("Chercher")
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("rebuy-\(wine.id)")
    }
}

private extension RebuyWine {
    var item: HomeWineList.Item {
        .init(
            id: id, wineId: id, subtype: subtype, color: color,
            producer: producer, name: name, vintage: vintage, domain: producer,
            labelFamily: labelFamily, labelTraits: labelTraits, appellation: appellation
        )
    }
}

struct RebuySheet: View {
    let wine: RebuyWine
    let offer: RebuyOffer?
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var contentHeight: CGFloat?
    private let detailColor = Color(light: 0x665F62, dark: 0xC2B9BC)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if let offer {
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: offer.merchant)
                            .font(.callout.weight(.semibold))
                        let date = offer.checkedAt.formatted(.dateTime.day().month().year().locale(locale))
                        Text("75 cl · TTC hors livraison · Relevé le \(date)")
                            .font(.footnote)
                            .foregroundStyle(detailColor)
                    }
                }
                actions
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(sheetHeight), .large])
        .presentationDragIndicator(.visible)
    }

    private var sheetHeight: CGFloat {
        contentHeight ?? (offer == nil ? 170 : 290)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            HStack(spacing: 12) {
                BottleArtwork(
                    style: wine.item.style, producer: wine.producer, name: wine.name, vintage: wine.vintage,
                    appellation: wine.appellation, height: 80
                )
                .rotationEffect(.degrees(10))
                .frame(width: 38)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: wine.title)
                        .font(.title2.bold())
                        .tracking(-0.5)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle = wine.item.subtitle {
                        Text(verbatim: subtitle)
                            .font(.subheadline)
                            .foregroundStyle(detailColor)
                    }
                    if let price = wine.savedPrice {
                        Text("\(price) sur la fiche")
                            .font(.footnote)
                            .foregroundStyle(detailColor)
                            .accessibilityIdentifier("rebuy-saved-price")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.bold())
                    .frame(width: 34, height: 34)
                    .background(.quaternary, in: .circle)
                    .frame(width: 44, height: 44, alignment: .topTrailing)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Fermer"))
            .accessibilityIdentifier("rebuy-close")
        }
    }

    private var actions: some View {
        VStack(spacing: 4) {
            if let offer {
                Link(destination: offer.url) {
                    HStack {
                        Text("Voir l’offre à \(offer.price(locale: locale))")
                        Image(systemName: "arrow.up.right").accessibilityHidden(true)
                    }
                    .rebuyAction(primary: true)
                }
                .accessibilityIdentifier("rebuy-shop")
            }
            if let url = wine.comparisonURL {
                Link(destination: url) {
                    HStack {
                        Image(systemName: "magnifyingglass").accessibilityHidden(true)
                        if offer != nil { Text("Comparer les prix") }
                        else { Text("Rechercher sur le web") }
                    }
                    .rebuyAction(primary: offer == nil)
                }
                .accessibilityIdentifier("rebuy-search")
            }
        }
    }
}

private extension View {
    func rebuyAction(primary: Bool) -> some View {
        self
            .font(primary ? .headline : .subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(primary ? Color.white : Color(light: 0x8B2442, dark: 0xF77B93))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: primary ? 50 : 44)
            .background(primary ? Color(light: 0x8B2442, dark: 0x992B4B) : .clear, in: Capsule())
            .contentShape(.rect)
    }
}

#if DEBUG
#Preview("Buy again") {
    HomeRebuySection(
        wines: DashboardPage.Content.rebuySample,
        offers: DashboardPage.Content.sampleOffers,
        onOpen: { _ in }
    )
}
#endif
