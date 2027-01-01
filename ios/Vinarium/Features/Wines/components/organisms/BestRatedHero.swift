import SwiftUI

/// What the page opens on: the region rated best, in its landscape with its best bottle, or
/// the drink rated best.
struct BestRatedHero: View {
    let best: WinesShowcase.Best
    let onTapped: () -> Void

    var body: some View {
        Button(action: onTapped) {
            VStack(alignment: .leading, spacing: 0) {
                Text(heading).font(.system(size: 13, weight: .semibold))
                Text(verbatim: name)
                    .font(.system(size: 30, weight: .bold))
                    .tracking(-1)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                detail.padding(.top, 2)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
            .multilineTextAlignment(.leading)
            .padding(EdgeInsets(top: 0, leading: 18, bottom: 15, trailing: 118))
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 232, alignment: .bottom)
            .background { scenery }
            .clipShape(.rect(cornerRadius: 24))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wines-best")
    }

    private var heading: LocalizedStringKey {
        switch best {
        case let .place(place, _):
            if case .country = place.card { "Pays le mieux noté" } else { "Région la mieux notée" }
        case .drink: "Le mieux noté"
        }
    }

    private var name: String {
        switch best {
        case let .place(place, _): place.card.name
        case let .drink(bottle, _): bottle.name
        }
    }

    private var bottle: WinesShowcase.Bottle {
        switch best {
        case let .place(_, bottle), let .drink(bottle, _): bottle
        }
    }

    private var landscape: BeverageArtwork.Landscape? {
        switch best {
        case let .place(place, _): place.card.landscape
        case let .drink(bottle, _): bottle.landscape
        }
    }

    @ViewBuilder
    private var detail: some View {
        HStack(spacing: 5) {
            switch best {
            case let .place(place, _):
                if let average = place.average {
                    AverageRating(average: average, size: 14, star: AverageRating.overPicture)
                    Text(verbatim: "·").accessibilityHidden(true)
                }
                Text("\(place.count) vins")
            case let .drink(bottle, stars):
                HStack(spacing: 3) {
                    Image(systemName: "star.fill").font(.system(size: 12)).foregroundStyle(AverageRating.overPicture)
                    Text(verbatim: "\(stars)").fontWeight(.semibold)
                }
                .fixedSize()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Note : \(stars) sur \(5)"))
                if let producer = bottle.producer {
                    Text(verbatim: "·").accessibilityHidden(true)
                    Text(verbatim: producer)
                }
            }
        }
        .font(.system(size: 14, weight: .medium))
        .lineLimit(1)
    }

    private var scenery: some View {
        GeometryReader { geometry in
            LandscapeFill(
                landscape: landscape, framing: .init(anchor: UnitPoint(x: 0.5, y: 0.5)), captionBlur: 0.32...0.54
            )
            TiltedBottle(
                bottle: bottle, height: bottle.beverageType == .wine ? 330 : 292,
                center: CGPoint(x: geometry.size.width - 65, y: 124)
            )
            .shadow(color: .black.opacity(0.34), radius: 6, y: 4)
        }
    }
}

#Preview {
    VStack {
        if let best = WinesShowcase.preview.best { BestRatedHero(best: best) {} }
        if let best = WinesShowcase.previewFew.best { BestRatedHero(best: best) {} }
    }
    .padding(20)
}
