import SwiftUI

/// One wine as a card on a home shelf: the bottle tilted on the left over the wine's colours,
/// a red price tag in the top trailing corner, the name and a line under it at the bottom.
/// Square on the "À racheter" shelf; narrower on the favourites, with the same height and bottle.
struct HomeWineCard: View {
    let item: HomeWineList.Item
    let title: String
    let subtitle: String?
    /// The price on the tag; nil shows `fallbackTag`, or no tag at all.
    let price: String?
    var fallbackTag: LocalizedStringKey?
    /// The name's line count: two on the "À racheter" shelf, one on the favourites.
    var titleLines = 2
    /// Width over height: 1 for a square card.
    var aspectRatio: CGFloat = 1

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if typeSize.isAccessibilitySize {
                illustration.frame(height: 180)
                caption.fixedSize(horizontal: false, vertical: true)
            } else {
                Color.clear.aspectRatio(aspectRatio, contentMode: .fit)
                    .overlay {
                        VStack(spacing: 6) {
                            illustration
                            caption
                        }
                    }
            }
        }
        .background { HomeWineBackdrop(tint: item.tint, square: true) }
        .clipShape(.rect(cornerRadius: 16, style: .continuous))
        .contentShape(.rect)
    }

    private var illustration: some View {
        GeometryReader { geometry in
            let size = geometry.size
            // Sized on the card's longer side, so a narrow card keeps the square card's bottle.
            BottleArtwork(
                style: item.style, producer: item.producer, name: item.name, vintage: item.vintage,
                appellation: item.appellation,
                height: min(size.height * 0.93, max(size.width, size.height / aspectRatio) * 0.62)
            )
            .rotationEffect(.degrees(12))
            .position(x: min(size.width * 0.22, 38), y: size.height / 2 + 4)

            if price != nil || fallbackTag != nil {
                tag
                    .padding([.top, .trailing], 12)
                    .frame(width: size.width * (aspectRatio < 1 ? 0.7 : 0.62), alignment: .trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: title)
                .font(.callout.weight(.semibold))
                .tracking(-0.4)
                .lineLimit(typeSize.isAccessibilitySize ? nil : titleLines)
            if let subtitle {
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
        HStack(spacing: 5) {
            if let price {
                Circle().frame(width: 4.5, height: 4.5).accessibilityHidden(true)
                Text(verbatim: price).monospacedDigit()
            } else if let fallbackTag {
                Text(fallbackTag)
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

/// The red tag, pointed on the left when it carries a price.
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

#Preview {
    let item = DashboardPage.Content.sample.favorites[0]
    HStack(alignment: .top, spacing: 13) {
        HomeWineCard(item: item, title: item.name, subtitle: item.subtitle, price: "26 €", fallbackTag: "Chercher")
        HomeWineCard(
            item: item, title: item.name, subtitle: item.vintageFirstSubtitle, price: "26 €",
            titleLines: 1, aspectRatio: 0.8
        )
    }
    .padding(20)
}
