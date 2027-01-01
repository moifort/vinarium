import SwiftUI

private let tileGround = Color(.secondarySystemBackground)

/// The four figures of the page in the sky of the main drink's landscape.
struct DrinksHeader: View {
    let figures: WinesShowcase.Figures
    let mainDrink: WinesShowcase.Drink

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            figure(figures.drinks, "Alcools")
            Spacer(minLength: 0)
            figure(figures.tastings, "Dégustations")
            Spacer(minLength: 0)
            figure(figures.countries, "wines.countries")
            Spacer(minLength: 0)
            figure(figures.favorites, "Favoris")
        }
        // Always over a light sky.
        .foregroundStyle(Color(hex: 0x1D1B1C))
        .padding(.horizontal, 18)
        .padding(.top, 13)
        .frame(maxWidth: .infinity)
        .frame(height: 160, alignment: .top)
        .background { LandscapeFill(landscape: landscape, framing: framing) }
        .clipShape(.rect(cornerRadius: 24))
        .accessibilityIdentifier("wines-figures")
    }

    private func figure(_ value: Int, _ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value, format: .number)
                .font(.system(size: 26, weight: .bold))
                .tracking(-0.8)
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .tracking(-0.1)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
    }

    private var landscape: BeverageArtwork.Landscape? {
        switch mainDrink {
        case .wine: VineyardAtlas.shipped?.entries.first { $0.id == "fr-nuits" }?.photo
        case .beer: .init(file: "header-beer.webp", sky: "#9FB2C9", ground: "#8A5A1E")
        case .spirit: .init(file: "header-spirit.webp", sky: "#A9B4C9", ground: "#4A3A22")
        }
    }

    private var framing: LandscapeFill.Framing {
        .init(anchor: UnitPoint(x: 0.5, y: mainDrink == .wine ? 0.48 : 0.77))
    }
}

/// The last two bottles received: the latest large in front, the one before it smaller
/// behind.
struct GiftsTile: View {
    let bottles: [WinesShowcase.Bottle]
    let onTapped: () -> Void

    var body: some View {
        WineTile(identifier: "wines-gifts", onTapped: onTapped) {
            GeometryReader { geometry in
                // Drawn for a tile 170 points wide, centred in a wider one.
                let left = geometry.size.width / 2 - 85
                ZStack {
                    if bottles.count > 1 {
                        bottle(bottles[1], zoom: 0.84, center: CGPoint(x: left + 133, y: 54), angle: 16)
                        bottle(bottles[0], zoom: 1.22, center: CGPoint(x: left + 61, y: 68), angle: 8)
                    } else if let only = bottles.first {
                        bottle(only, zoom: 1.18, center: CGPoint(x: left + 85, y: 66), angle: 12)
                    }
                }
                .mask {
                    LinearGradient(
                        stops: [.init(color: .black, location: 0.58), .init(color: .clear, location: 0.81)],
                        startPoint: .top, endPoint: .bottom
                    )
                }
            }
            .background { if let first = bottles.first { HomeWineBackdrop(tint: first.tint, square: true) } }
            .overlay(alignment: .bottomLeading) { WineTileTitle("Cadeaux") }
        }
    }

    /// Beers and spirits are wider for their height: drawn shorter, the labels match.
    private func bottle(_ bottle: WinesShowcase.Bottle, zoom: CGFloat, center: CGPoint, angle: Double) -> some View {
        TiltedBottle(
            bottle: bottle, height: (bottle.beverageType == .wine ? 350 : 316) * zoom, center: center, angle: .degrees(angle)
        )
        .shadow(color: .black.opacity(0.3), radius: 5, y: 4)
    }
}

/// How the drinks rated spread over the stars.
struct RatingsTile: View {
    let levels: [WinesShowcase.RatingLevel]
    let onTapped: () -> Void

    var body: some View {
        WineTile(identifier: "wines-ratings", onTapped: onTapped) {
            bars
                .overlay(alignment: .bottomLeading) { WineTileTitle("Notés") }
                .background(tileGround)
        }
    }

    private var bars: some View {
        let most = levels.map(\.count).max() ?? 1
        return VStack(spacing: levels.count > 3 ? 7 : 14) {
            ForEach(levels, id: \.stars) { level in
                HStack(spacing: 7) {
                    HStack(spacing: 3) {
                        Text(verbatim: "\(level.stars)")
                            .font(.system(size: 13, weight: .semibold))
                            .monospacedDigit()
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.yellow)
                    }
                    .frame(width: 28, alignment: .leading)
                    GeometryReader { geometry in
                        Capsule()
                            .fill(.yellow)
                            .frame(width: max(10, geometry.size.width * CGFloat(level.count) / CGFloat(most)))
                    }
                    .frame(height: 10)
                    Text(level.count, format: .number)
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 18, alignment: .trailing)
                }
                .frame(height: 15)
            }
        }
        .padding(.horizontal, 15)
        .padding(.top, 17)
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityHidden(true)
    }
}

/// What a drink worth four stars or more costs on average.
struct GoodPriceTile: View {
    /// In euros.
    let price: Double
    let onTapped: () -> Void

    var body: some View {
        WineTile(identifier: "wines-good-price", onTapped: onTapped) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: Money.glued(price))
                    .font(.system(size: 40, weight: .bold))
                    .tracking(-1.6)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("en moyenne pour un 4 ou 5 étoiles")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: 130, alignment: .leading)
            }
            .padding(.horizontal, 15)
            .padding(.top, 13)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .overlay(alignment: .bottomLeading) { WineTileTitle("Le bon prix") }
            .background(tileGround)
        }
    }
}

private struct WineTile<Content: View>: View {
    let identifier: String
    let onTapped: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        Button(action: onTapped) {
            content
                .frame(maxWidth: .infinity)
                .frame(height: 170)
                .clipShape(.rect(cornerRadius: 24))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}

private struct WineTileTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title)
            .font(.system(size: 20, weight: .bold))
            .tracking(-0.5)
            .padding(.leading, 15)
            .padding(.bottom, 13)
    }
}

#Preview("Tiles") {
    ScrollView {
        VStack(spacing: 13) {
            DrinksHeader(figures: WinesShowcase.preview.figures, mainDrink: .wine)
            DrinksHeader(figures: WinesShowcase.previewBeer.figures, mainDrink: .beer)
            DrinksHeader(figures: .init(drinks: 36_000, tastings: 4_200, countries: 104, favorites: 2_000), mainDrink: .spirit)
            HStack(spacing: 13) {
                GiftsTile(bottles: WinesShowcase.preview.gifts) {}
                RatingsTile(levels: WinesShowcase.preview.ratings) {}
            }
            HStack(spacing: 13) {
                GoodPriceTile(price: 38) {}
                GoodPriceTile(price: 12_400) {}
            }
            HStack(spacing: 13) {
                GiftsTile(bottles: WinesShowcase.previewBeer.gifts) {}
                GiftsTile(bottles: WinesShowcase.previewSpirits.gifts) {}
            }
            GiftsTile(bottles: [.oaked]) {}
        }
        .padding(20)
    }
}
