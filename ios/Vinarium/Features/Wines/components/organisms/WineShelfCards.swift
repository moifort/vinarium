import SwiftUI

/// The dark ink of words over a light sky, in both appearances.
private let ink = Color(hex: 0x1D1B1C)

/// A drink someone recommended, their words first.
struct AdviceCard: View {
    let advice: WinesShowcase.Advice
    var portrait: Data?
    let onTapped: () -> Void

    var body: some View {
        Button(action: onTapped) {
            VStack(alignment: .leading, spacing: 0) {
                if let comment = advice.comment {
                    Text("« \(comment) »")
                        .font(.system(size: 16, weight: .medium))
                        .tracking(-0.3)
                        .lineLimit(3)
                    Spacer(minLength: 6)
                    HStack(spacing: 4) {
                        Text(verbatim: advice.bottle.name)
                        if let price {
                            Text(verbatim: "·").accessibilityHidden(true)
                            Text(verbatim: price).fixedSize()
                        }
                    }
                    .font(.footnote)
                    .opacity(0.86)
                    .lineLimit(1)
                } else {
                    Text(verbatim: advice.bottle.name)
                        .font(.system(size: 20, weight: .bold))
                        .tracking(-0.5)
                        .lineLimit(3)
                    if let price { Text(verbatim: price).font(.footnote).opacity(0.86) }
                    Spacer(minLength: 6)
                }
                if let person = advice.person {
                    HStack(spacing: 7) {
                        CompanionAvatars(
                            people: [TastingCompanion(name: person, thumbnail: portrait)], size: 26, border: .clear
                        )
                        Text(verbatim: person)
                            .font(.system(size: 14, weight: .semibold))
                            .lineLimit(1)
                    }
                    .padding(.top, 6)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(EdgeInsets(top: 14, leading: 124, bottom: 13, trailing: 14))
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 158)
            .background {
                GeometryReader { _ in
                    TiltedBottle(bottle: advice.bottle, height: 222, center: CGPoint(x: 56, y: 92))
                }
            }
            .background { HomeWineBackdrop(tint: advice.bottle.tint, square: true) }
            .clipShape(.rect(cornerRadius: 20))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wines-advice")
    }

    private var price: String? { advice.bottle.price.flatMap { $0.isFinite && $0 > 0 ? Money.glued($0) : nil } }
}

/// A drink opened around this day last year, in the landscape it comes from.
struct MemoryCard: View {
    let memory: WinesShowcase.Memory
    let onTapped: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: onTapped) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Text(verbatim: month).font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if let rating = memory.rating {
                        HStack(spacing: 1) {
                            ForEach(0..<rating, id: \.self) { _ in Image(systemName: "star.fill") }
                        }
                        .font(.system(size: 11))
                        .fixedSize()
                        .foregroundStyle(Color(hex: 0xFFD60A))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("Note : \(rating) sur \(5)"))
                    }
                }
                Text(verbatim: memory.bottle.name)
                    .font(.system(size: 20, weight: .bold))
                    .tracking(-0.5)
                    .lineLimit(2)
                    .padding(.top, 2)
                if !memory.contacts.isEmpty {
                    Text("Avec \(memory.contacts.formatted(.list(type: .and)))")
                        .font(.system(size: 15))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.28), radius: 1.5, y: 1)
            .multilineTextAlignment(.leading)
            .padding(EdgeInsets(top: 13, leading: 16, bottom: 13, trailing: 104))
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 172, alignment: .bottom)
            .background { scenery }
            .clipShape(.rect(cornerRadius: 20))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wines-memory")
    }

    /// "Décembre 2025": a heading, so its first letter is a capital in every language.
    private var month: String {
        let text = memory.date.formatted(.dateTime.month(.wide).year())
        return text.prefix(1).localizedUppercase + text.dropFirst()
    }

    /// The landscape, and the bottle on the right with its label at mid-height.
    private var scenery: some View {
        GeometryReader { geometry in
            LandscapeFill(
                landscape: memory.bottle.landscape,
                framing: .init(zoom: 1.15, anchor: UnitPoint(x: 0, y: 0.83)), captionBlur: LandscapeFill.tallCaption
            )
            .overlay(.black.opacity(colorScheme == .dark ? 0.25 : 0))
            TiltedBottle(
                bottle: memory.bottle, height: memory.bottle.beverageType == .wine ? 316 : 292,
                center: CGPoint(x: geometry.size.width - 56, y: 86)
            )
            .shadow(color: .black.opacity(0.34), radius: 6, y: 4)
        }
    }
}

/// The places or the styles two by two, one above the other, on a single shelf. An odd
/// last one takes both rows.
struct LandscapeColumns: View {
    let places: [WinesShowcase.Place]
    let onTapped: (WinesShowcase.Card) -> Void

    static let rowHeight: CGFloat = 132
    static let spacing: CGFloat = 12

    var body: some View {
        ForEach(Array(stride(from: 0, to: places.count, by: 2)), id: \.self) { index in
            VStack(spacing: Self.spacing) {
                card(places[index], height: index + 1 < places.count || places.count == 1 ? Self.rowHeight : Self.rowHeight * 2 + Self.spacing)
                if index + 1 < places.count { card(places[index + 1], height: Self.rowHeight) }
            }
            .frame(width: 160)
        }
    }

    private func card(_ place: WinesShowcase.Place, height: CGFloat) -> some View {
        LandscapeCard(place: place, height: height) { onTapped(place.card) }
    }
}

private struct LandscapeCard: View {
    let place: WinesShowcase.Place
    let height: CGFloat
    let onTapped: () -> Void

    private var card: WinesShowcase.Card { place.card }

    var body: some View {
        Button(action: onTapped) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: card.name)
                    .font(.system(size: 17, weight: .bold))
                    .tracking(-0.4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundStyle(card.hasDarkSky ? .white : ink)
                    .shadow(color: .black.opacity(card.hasDarkSky ? 0.4 : 0), radius: 1.5, y: 1)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    if let average = place.average { AverageRating(average: average, star: AverageRating.overPicture) }
                    Spacer(minLength: 0)
                    count
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 1.5, y: 1)
            }
            .padding(EdgeInsets(top: 11, leading: 13, bottom: 10, trailing: 13))
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: height)
            .background {
                // The same band under the figures, whatever the card's height.
                LandscapeFill(
                    landscape: card.landscape, framing: card.framing,
                    captionBlur: (17 / height)...(40 / height)
                )
            }
            .clipShape(.rect(cornerRadius: 18))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wines-landscape")
    }

    private var count: Text {
        if case .style = card { Text("\(place.count) alcools") } else { Text("\(place.count) vins") }
    }
}

private extension WinesShowcase.Card {
    var hasDarkSky: Bool { self == .style(.beer, .stout) || self == .style(.beer, .brune) }

    /// Some photographs have a tree or a roof where the name goes: those are zoomed, or
    /// turned round, onto their open sky.
    var framing: LandscapeFill.Framing {
        switch self {
        case .style(.beer, .amber):
            .init(zoom: 1.46, anchor: .topLeading, shift: CGSize(width: 0, height: -0.1))
        case .style(.beer, .ipa):
            .init(zoom: 1.48, flipped: true, anchor: .top, shift: CGSize(width: 0.24, height: -0.36))
        case .style(.beer, .triple):
            .init(zoom: 1.44, flipped: true, anchor: .top, shift: CGSize(width: 0.22, height: -0.16))
        case .style(.spirit, .gin):
            .init(zoom: 1.28, flipped: true, anchor: .top, shift: CGSize(width: 0.14, height: -0.1))
        default:
            .init(anchor: .top)
        }
    }
}

/// A kind of drink: its bottle and its glass where they come from. The blur under the
/// name is part of the picture.
struct KindCard: View {
    let level: WinesShowcase.KindLevel
    let onTapped: () -> Void

    private var kind: WinesShowcase.Kind { level.kind }

    var body: some View {
        Button(action: onTapped) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: kind.name)
                    .font(.system(size: 14, weight: .bold))
                    .tracking(-0.3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let average = level.average {
                    AverageRating(average: average, size: 12.5, star: AverageRating.overPicture)
                }
            }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 1.5, y: 1)
                .padding(10)
                .frame(width: 112, height: 150, alignment: .bottomLeading)
                .background {
                    LandscapeFill(landscape: .init(file: "type-\(kind.rawValue).webp", sky: "#D9B48A", ground: "#2A2016"))
                }
                .clipShape(.rect(cornerRadius: 18))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wines-kind-\(kind.rawValue)")
    }
}

#Preview("Cards") {
    ScrollView {
        VStack(spacing: 13) {
            ForEach(WinesShowcase.preview.recommended) { AdviceCard(advice: $0) {} }
            ForEach(WinesShowcase.preview.yearAgo) { MemoryCard(memory: $0) {} }
        }
        .padding(20)
    }
}

#Preview("Landscapes") {
    ScrollView(.horizontal) {
        VStack(alignment: .leading) {
            HStack { ForEach(WinesShowcase.previewEverything.kinds) { KindCard(level: $0) {} } }
            ForEach(WinesShowcase.previewStyles.sections) { section in
                HStack { LandscapeColumns(places: section.places) { _ in } }
            }
        }
        .padding(20)
    }
}
