import SwiftUI

struct HomeRebuySection: View {
    let wines: [RebuyWine]
    let offers: [String: RebuyOffer]
    let onOpen: (RebuyWine) -> Void

    var body: some View {
        VStack(spacing: 9) {
            HomeSectionHeader(title: "À racheter")
            ForEach(wines) { wine in
                Button {
                    onOpen(wine)
                } label: {
                    RebuyBottle(wine: wine, offer: offers[wine.id])
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("rebuy-\(wine.id)")
                .padding(.horizontal, 20)
            }
        }
    }
}

private struct RebuyBottle: View {
    let wine: RebuyWine
    let offer: RebuyOffer?
    var expanded = false
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    private var item: HomeWineList.Item {
        .init(
            id: wine.id, wineId: wine.id, subtype: wine.subtype, color: wine.color,
            producer: wine.producer, name: wine.name, vintage: wine.vintage,
            labelFamily: wine.labelFamily, labelTraits: wine.labelTraits, appellation: wine.appellation
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            HomeWineArtwork(item: item)
                .frame(width: expanded ? 98 : 74, height: expanded ? 120 : 90)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: wine.title)
                    .font(.body.weight(.semibold))
                    .tracking(-0.45)
                    .lineLimit(expanded || typeSize.isAccessibilitySize ? nil : 2)
                let detail = [wine.producer, wine.vintage.map(String.init)].compactMap(\.self).joined(separator: " · ")
                if !detail.isEmpty {
                    Text(verbatim: detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(expanded || typeSize.isAccessibilitySize ? nil : 2)
                }
                if let stars = wine.rating {
                    HStack(spacing: 1) {
                        ForEach(1...5, id: \.self) { i in
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .opacity(i <= stars ? 1 : 0.22)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Note : \(stars) sur \(5)"))
                }
                if !expanded && typeSize.isAccessibilitySize { tag }
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !expanded && !typeSize.isAccessibilitySize {
                tag.padding(.leading, 6)
                    .padding(.top, 10)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(.trailing, 10)
        .frame(minHeight: expanded ? 130 : 92)
        .background {
            let shape = RoundedRectangle(cornerRadius: expanded ? 16 : 10, style: .continuous)
            shape.fill(Color(light: 0xF6F5F6, dark: 0x232325))
            shape.fill(RadialGradient(
                colors: [item.tint.tile.opacity(colorScheme == .dark ? 0.27 : 0.67), .clear],
                center: UnitPoint(x: 0.08, y: 0.52), startRadius: 0, endRadius: 100
            ))
            shape.strokeBorder(.primary.opacity(0.04), lineWidth: 1)
        }
        .contentShape(.rect)
    }

    private var tag: some View {
        HStack(spacing: 5) {
            if let offer {
                Circle().frame(width: 4.5, height: 4.5).accessibilityHidden(true)
                Text(verbatim: offer.price(locale: locale)).monospacedDigit()
            } else {
                Text("Chercher")
            }
        }
        .font(.subheadline.weight(.semibold))
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .fixedSize()
        .foregroundStyle(.white)
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(Color(hex: 0xBD1837))
        .clipShape(PriceTag(pointed: offer != nil))
    }
}

private struct PriceTag: Shape {
    let pointed: Bool
    func path(in rect: CGRect) -> Path {
        guard pointed else { return Path(roundedRect: rect, cornerRadius: 5) }
        var path = Path()
        path.move(to: .init(x: 0, y: rect.midY))
        path.addLine(to: .init(x: 10, y: 0))
        path.addArc(tangent1End: .init(x: rect.maxX, y: 0), tangent2End: .init(x: rect.maxX, y: rect.midY), radius: 5)
        path.addArc(tangent1End: .init(x: rect.maxX, y: rect.maxY), tangent2End: .init(x: 10, y: rect.maxY), radius: 5)
        path.addLine(to: .init(x: 10, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct RebuySheet: View {
    let wine: RebuyWine
    let offer: RebuyOffer?
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Où l’acheter ?")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.bold())
                            .foregroundStyle(.secondary)
                            .frame(width: 36, height: 36)
                            .background(.quaternary, in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Fermer"))
                    .accessibilityIdentifier("rebuy-close")
                }
                RebuyBottle(wine: wine, offer: nil, expanded: true)
                VStack(alignment: .leading, spacing: 4) {
                    if let offer {
                        HStack {
                            Text(verbatim: offer.merchant)
                            Spacer()
                            Text(verbatim: offer.price(locale: locale)).fixedSize()
                        }
                        .font(.headline)
                        let date = offer.checkedAt.formatted(.dateTime.day().month().year().locale(locale))
                        Text("75 cl · TTC hors livraison · Relevé le \(date)")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Text("Prix à vérifier").font(.headline)
                        Text("Aucune offre confirmée pour ce millésime.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                VStack(spacing: 4) {
                    if let offer {
                        Link(destination: offer.url) {
                            HStack {
                                Text("Voir chez le caviste")
                                Image(systemName: "arrow.up.right")
                            }
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(Color(hex: 0x8B2442), in: .capsule)
                        }
                        .accessibilityIdentifier("rebuy-shop")
                    }
                    if let url = wine.comparisonURL {
                        Link(destination: url) {
                            HStack {
                                Image(systemName: "magnifyingglass")
                                if offer != nil { Text("Comparer sur le web") }
                                else { Text("Rechercher sur le web") }
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(light: 0x8B2442, dark: 0xF77B93))
                            .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .accessibilityIdentifier("rebuy-search")
                    }
                }
            }
            .padding(20)
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(offer == nil ? 345 : 398), .large])
        .presentationDragIndicator(.visible)
    }
}

#if DEBUG
#Preview("Buy again") {
    HomeRebuySection(
        wines: DashboardPage.Content.rebuySample.rebuy,
        offers: DashboardPage.Content.sampleOffers,
        onOpen: { _ in }
    )
}
#endif
