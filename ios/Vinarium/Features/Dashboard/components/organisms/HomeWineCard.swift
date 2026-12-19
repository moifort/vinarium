import SwiftUI

/// One wine as a card on a home shelf: the bottle framed close on its label, tilted, the label
/// halfway up the card on the left, the neck cut by the top edge and the glass melting away
/// above the name. A tag sits in the top trailing corner (a red price, the slot, or the way
/// out), the name and a line under it at the bottom. Square on the "À racheter" shelf; narrower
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
        .clipShape(.rect(cornerRadius: 16, style: .continuous))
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
                    .padding(.top, 12)
                    .padding(.trailing, 7)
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
        case let .slot(position): HomeWinePosition(position: position).opacity(0.9)
        case .exit: HomeWineExit().opacity(0.9)
        }
    }

    private func priceTag(_ price: String?, label: LocalizedStringKey? = nil) -> some View {
        HStack(spacing: 5) {
            if let price {
                Circle().frame(width: 4.5, height: 4.5).accessibilityHidden(true)
                Text(verbatim: price).monospacedDigit()
            } else if let label {
                Text(label)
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

extension HomeWineCard {
    enum Tag {
        /// A red tag, pointed, with the price.
        case price(String)
        /// A red tag with a word, when there is no price ("Chercher").
        case label(LocalizedStringKey)
        /// The slot the bottle holds, outlined.
        case slot(String)
        /// The bottle left the cellar, outlined, with an arrow up.
        case exit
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
        HomeWineCard(item: item, title: item.name, subtitle: item.subtitle, tag: .label("Chercher"))
        HomeWineCard(
            item: item, title: item.name, subtitle: item.vintageFirstSubtitle, tag: .price("26 €"),
            titleLines: 1, aspectRatio: 0.8
        )
        HomeWineCard(
            item: item, title: item.name, subtitle: item.vintageFirstSubtitle, tag: .exit,
            titleLines: 1, aspectRatio: 0.8
        )
    }
    .padding(20)
}
