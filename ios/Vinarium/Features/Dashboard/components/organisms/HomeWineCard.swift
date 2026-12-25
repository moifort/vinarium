import SwiftUI

/// One wine as a card on a home shelf: the bottle framed close on its label, tilted, the label
/// halfway up the card on the left, the neck cut by the top edge and the glass melting away
/// above the name. A price, rating or heart sits in the top trailing corner.
/// Square on the "À racheter" shelf; narrower
/// on the home's shelves, with the same height.
struct HomeWineCard: View {
    let item: HomeWineList.Item
    let title: String
    let subtitle: String?
    /// The subtitle read out, when it carries an abbreviation.
    var spokenSubtitle: String? = nil
    /// What the top trailing corner says; nil leaves it empty.
    let tag: Tag?
    /// The name's line count: two on the "À racheter" shelf, one on the favourites.
    var titleLines = 2
    /// Width over height: 1 for a square card.
    var aspectRatio: CGFloat = 1
    /// The bottom corners' rounding: none when the card goes on below, as on the cave.
    var bottomRadius: CGFloat = 16

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if typeSize.isAccessibilitySize {
                illustration.frame(height: 180)
                caption.fixedSize(horizontal: false, vertical: true)
            } else {
                Color.clear.aspectRatio(aspectRatio, contentMode: .fit)
                    .overlay { illustration }
                    .overlay(alignment: .bottomLeading) { caption }
            }
        }
        .background { HomeWineBackdrop(tint: item.tint, square: true) }
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: 16, bottomLeadingRadius: bottomRadius,
            bottomTrailingRadius: bottomRadius, topTrailingRadius: 16, style: .continuous
        ))
        .contentShape(.rect)
    }

    private var illustration: some View {
        GeometryReader { geometry in
            let size = geometry.size
            // Sized on the card's longer side, so a narrow card keeps the square card's bottle.
            let height = max(size.width, size.height / aspectRatio) * 1.13
            let scale = height / 300
            let style = item.style
            let label = style.labelCenter
            BottleArtwork(
                style: style, producer: item.producer, name: item.name, vintage: item.vintage,
                appellation: item.appellation, height: height, legible: true
            )
            // Turned around its label, which then lands on the card's left, halfway up.
            .rotationEffect(
                .degrees(12), anchor: UnitPoint(x: label.x / style.canvasWidth, y: label.y / 300)
            )
            .position(
                x: size.width * 0.22 + style.canvasWidth * scale / 2 - label.x * scale,
                y: size.height / 2 + height / 2 - label.y * scale
            )
            .mask {
                LinearGradient(
                    stops: [.init(color: .black, location: 0.5), .init(color: .clear, location: 0.74)],
                    startPoint: .top, endPoint: .bottom
                )
            }

            if let tag {
                corner(tag)
                    .padding(.top, 11)
                    .padding(.trailing, tag.trailingInset)
                    .frame(width: size.width * (aspectRatio < 1 ? 0.7 : 0.62), alignment: .trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .clipped()
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: title)
                .font(.callout.weight(.semibold))
                .tracking(-0.4)
                .lineLimit(typeSize.isAccessibilitySize ? nil : titleLines)
            if let subtitle {
                Text(verbatim: subtitle)
                    .accessibilityLabel(Text(verbatim: spokenSubtitle ?? subtitle))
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

    @ViewBuilder
    private func corner(_ tag: Tag) -> some View {
        switch tag {
        case let .price(price): PriceTag(content: .price(price))
        case let .label(label): PriceTag(content: .label(label))
        case let .count(count): PriceTag(content: .count(count))
        case .favorite:
            Image(systemName: "heart.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 20)
                .foregroundStyle(.red)
                .padding(.top, 2)
                .accessibilityLabel(Text("Favori"))
        case let .rating(stars):
            HStack(spacing: 3) {
                Image(systemName: "star.fill").foregroundStyle(.yellow)
                Text(verbatim: "\(stars)/5")
            }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(Color(light: 0xFFFFFF, dark: 0x141414).opacity(0.8), in: Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Note : \(stars) sur \(5)"))
        }
    }
}

extension HomeWineCard {
    enum Tag {
        /// A red tag, pointed, with the price.
        case price(String)
        /// A red tag with a word, when there is no price ("Chercher").
        case label(LocalizedStringKey)
        /// A red tag with how many bottles of the wine stand in the cellar ("× 9").
        case count(Int)
        case rating(Int)
        case favorite

        /// A red tag runs off the card's right edge, as if wrapped around it.
        var trailingInset: CGFloat {
            switch self {
            case .price, .label, .count: 0
            case .rating: 10
            case .favorite: 13
            }
        }
    }
}

#Preview {
    let item = DashboardPage.Content.sample.favorites[0]
    HStack(alignment: .top, spacing: 13) {
        HomeWineCard(item: item, title: item.name, subtitle: item.subtitle, tag: .label("Chercher"))
        HomeWineCard(
            item: item, title: item.name, subtitle: item.vintageFirstSubtitle, tag: .price("26 €"),
            titleLines: 1, aspectRatio: 0.8
        )
        HomeWineCard(
            item: item, title: item.name, subtitle: item.vintageFirstSubtitle, tag: .rating(4),
            titleLines: 1, aspectRatio: 0.8
        )
    }
    .padding(20)
}
