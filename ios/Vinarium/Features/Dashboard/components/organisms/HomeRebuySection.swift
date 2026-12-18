import SwiftUI

struct HomeRebuySection: View {
    let wines: [RebuyWine]
    let offers: [String: RebuyOffer]
    let onOpen: (RebuyWine) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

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
            RebuyCard(wine: wine, offer: offers[wine.id])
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

private struct RebuyMark: View {
    let wine: RebuyWine

    var body: some View {
        if wine.isFavorite {
            Image(systemName: "heart.fill")
                .font(.system(size: 18))
                .foregroundStyle(Color(light: 0xBD1837, dark: 0xFF617B))
                .accessibilityLabel(Text("Favori"))
        } else if let stars = wine.rating, (4...5).contains(stars) {
            HStack(spacing: 1) {
                ForEach(1...5, id: \.self) { i in
                    Image(systemName: "star.fill")
                        .font(.system(size: 11))
                        .opacity(i <= stars ? 1 : 0.22)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Note : \(stars) sur \(5)"))
        }
    }
}

private struct RebuyCard: View {
    let wine: RebuyWine
    let offer: RebuyOffer?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if typeSize.isAccessibilitySize {
                illustration.frame(height: 180)
                caption.fixedSize(horizontal: false, vertical: true)
            } else {
                Color.clear.aspectRatio(1, contentMode: .fit)
                    .overlay {
                        VStack(spacing: 6) {
                            illustration
                            caption
                        }
                    }
            }
        }
        .background { HomeWineBackdrop(tint: wine.item.tint, square: true) }
        .clipShape(.rect(cornerRadius: 16, style: .continuous))
        .contentShape(.rect)
    }

    private var illustration: some View {
        GeometryReader { geometry in
            let size = geometry.size
            BottleArtwork(
                style: wine.item.style, producer: wine.producer, name: wine.name, vintage: wine.vintage,
                appellation: wine.appellation, height: min(size.height * 0.93, size.width * 0.62)
            )
            .rotationEffect(.degrees(12))
            .position(x: size.width * 0.22, y: size.height / 2 + 4)

            VStack(alignment: .trailing, spacing: 0) {
                RebuyMark(wine: wine)
                    .frame(height: 20)
                Spacer(minLength: 0)
                tag
                Spacer(minLength: 0)
            }
            .padding(.vertical, 12)
            .padding(.trailing, 12)
            .frame(width: size.width * 0.62, height: size.height, alignment: .trailing)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: wine.title)
                .font(.callout.weight(.semibold))
                .tracking(-0.4)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            if let subtitle = wine.item.subtitle {
                Text(verbatim: subtitle)
                    .font(.footnote)
                    .tracking(-0.2)
                    .opacity(0.8)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.8)
            }
        }
        .allowsTightening(true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 13)
        .padding(.trailing, 8)
        .padding(.bottom, 12)
    }

    private var tag: some View {
        let price = offer?.price(locale: locale) ?? wine.savedPrice
        return HStack(spacing: 5) {
            if let price {
                Circle().frame(width: 4.5, height: 4.5).accessibilityHidden(true)
                Text(verbatim: price).monospacedDigit()
            } else {
                Text("Chercher")
            }
        }
        .font(.subheadline.weight(.semibold))
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .foregroundStyle(.white)
        .padding(.vertical, 4.5)
        .padding(.leading, price == nil ? 8 : 10)
        .padding(.trailing, 8)
        .background(Color(hex: 0xBD1837))
        .clipShape(PriceTag(pointed: price != nil))
    }
}

private struct RebuyBottle: View {
    let wine: RebuyWine
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 0) {
            HomeWineArtwork(item: wine.item)
                .frame(width: 98, height: 120)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: wine.title)
                    .font(.body.weight(.semibold))
                    .tracking(-0.45)
                if let subtitle = wine.item.subtitle {
                    Text(verbatim: subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                RebuyMark(wine: wine)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.trailing, 10)
        .frame(minHeight: 130)
        .background {
            let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
            shape.fill(Color(light: 0xF6F5F6, dark: 0x232325))
            shape.fill(RadialGradient(
                colors: [wine.item.tint.tile.opacity(colorScheme == .dark ? 0.27 : 0.67), .clear],
                center: UnitPoint(x: 0.08, y: 0.52), startRadius: 0, endRadius: 100
            ))
            shape.strokeBorder(.primary.opacity(0.04), lineWidth: 1)
        }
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
                RebuyBottle(wine: wine)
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
                if let price = wine.savedPrice {
                    HStack {
                        Text("Prix sur la fiche")
                        Spacer()
                        Text(verbatim: price).fixedSize()
                    }
                    .font(.headline)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("rebuy-saved-price")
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
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(sheetHeight), .large])
        .presentationDragIndicator(.visible)
    }

    private var sheetHeight: CGFloat {
        (offer == nil ? 345 : 398) + (wine.savedPrice == nil ? 0 : 40)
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
