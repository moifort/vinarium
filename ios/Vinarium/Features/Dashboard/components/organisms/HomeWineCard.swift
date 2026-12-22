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
        case let .price(price): priceTag(price)
        case let .label(label): priceTag(nil, label: label)
        case let .count(count): priceTag(nil, count: count)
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

    private func priceTag(_ price: String?, label: LocalizedStringKey? = nil, count: Int? = nil) -> some View {
        HStack(spacing: 5) {
            if let count {
                Text(verbatim: "× \(count)").monospacedDigit()
                    .accessibilityLabel(Text("\(count) bouteilles en cave"))
            } else if let price {
                Circle().frame(width: 4, height: 4).accessibilityHidden(true)
                // The currency sign sits against the figure: the space before it is dropped.
                Text(verbatim: price.replacing(/\s+(?=\D+$)/, with: "")).monospacedDigit()
            } else if let label {
                Text(label)
            }
        }
        .font(.footnote.weight(.semibold))
        .textCase(.uppercase)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .foregroundStyle(.white)
        .padding(.vertical, 3.5)
        .padding(.leading, price == nil ? 7 : 10)
        .padding(.trailing, 10)
        .background(Color(hex: 0xBD1837))
        // The band runs off the card's edge and turns around it: its end darkens as it bends away.
        .overlay(alignment: .trailing) {
            LinearGradient(colors: [.clear, .black.opacity(0.3)], startPoint: .leading, endPoint: .trailing)
                .frame(width: 6)
                .accessibilityHidden(true)
        }
        .clipShape(PriceTag(pointed: price != nil))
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

/// The red tag, pointed on the left when it carries a price, rounded there otherwise, and cut
/// square on the right, where it meets the card's edge and turns around it.
private struct PriceTag: Shape {
    let pointed: Bool
    func path(in rect: CGRect) -> Path {
        guard pointed else {
            return Path(
                roundedRect: rect,
                cornerRadii: .init(topLeading: 5, bottomLeading: 5, bottomTrailing: 0, topTrailing: 0)
            )
        }
        var path = Path()
        path.move(to: .init(x: 0, y: rect.midY))
        path.addLine(to: .init(x: 10, y: 0))
        path.addLine(to: .init(x: rect.maxX, y: 0))
        path.addLine(to: .init(x: rect.maxX, y: rect.maxY))
        path.addLine(to: .init(x: 10, y: rect.maxY))
        path.closeSubpath()
        return path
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
