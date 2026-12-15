import SwiftUI

/// The wines ready to open, a page each across the whole width, swiped through: the
/// bottle standing in a painted vineyard, its state over it ("Prêt à déguster"), the
/// wine's name large in a serif, the domain and the vintage, and at the foot the slot
/// and how many bottles wait there. The painting's sky runs up past the page, under
/// the figures and the bar, darkening into the page's ground at the top so the
/// figures read over it, and the hedge melts into the page at the foot. A tap opens
/// the wine; dots under the pages say which one is shown.
struct FeaturedWineCarousel: View {
    let items: [Item]
    var onOpen: (String) -> Void

    @State private var selection: String?

    static let cardHeight: CGFloat = 290
    /// How far each page's sky runs up past it, under the figures, the bar and the
    /// status bar.
    static let skyRise: CGFloat = 420
    /// How tall the ground is at the top of the sky before it melts away: up to the
    /// figures, which sit in the fade.
    private static let topFade: CGFloat = 250
    /// How far the top fade reaches into the painting.
    private static let fadeIntoPainting: CGFloat = 60
    /// How far the painting runs past the card's foot: its land lies lower than the
    /// card, the hedge melting under the dots.
    private static let drawnHeight: CGFloat = cardHeight + VineyardLandscape.cardDrop
    /// How tall the mist under the painting is, from the hedge's dissolve to the page's
    /// ground, which it reaches a little under the dots.
    private static let footFade: CGFloat = 45
    /// The room between the card and the dots, which sit up in the melting mist.
    private static let dotsLift: CGFloat = 27
    private static let dotsHeight: CGFloat = 36

    @Environment(\.colorScheme) private var colorScheme
    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(items) { item in
                        FeaturedWineCard(item: item) { onOpen(item.id) }
                            .containerRelativeFrame(.horizontal)
                            .background(alignment: .top) { backdrop(item) }
                            .id(item.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollIndicators(.hidden)
            .scrollPosition(id: $selection)
            // The skies run up under the figures and the bar, past the pager's frame.
            .scrollClipDisabled()
            .frame(height: Self.cardHeight)

            // The dots up in the hedge's melt into the page; a single wine keeps the
            // same room for the melt.
            Color.clear.frame(height: Self.dotsLift)
            if items.count > 1 {
                dots
            } else {
                Color.clear.frame(height: Self.dotsHeight)
            }
        }
        .onAppear { selection = selection ?? items.first?.id }
        .onChange(of: items.map(\.id)) { _, ids in
            if let selection, ids.contains(selection) { return }
            selection = ids.first
        }
    }

    /// A page's painting, its sky raised under the figures and its hedge melting into
    /// the page.
    private func backdrop(_ item: Item) -> some View {
        let sky = item.scene.skyTop
        let ground = Color(.systemBackground)
        return VStack(spacing: 0) {
            if isDark {
                sky.frame(height: Self.skyRise)
            } else {
                // A pale wash of the sky's own hue at the top, deepening into the sky
                // by the figures: no white band laid over it.
                LinearGradient(
                    stops: [
                        .init(color: ground, location: 0),
                        .init(color: ground, location: 0.38),
                        .init(color: Color(hex: 0xF1F7FD), location: 0.62),
                        .init(color: Color(hex: 0xD4E7F8), location: 0.84),
                        .init(color: sky, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: Self.skyRise)
            }
            painting(item)
        }
        .overlay(alignment: .top) {
            if isDark {
                // The page's ground at the top, melting into the sky past the figures
                // and a little into the painting, so the white figures read.
                VStack(spacing: 0) {
                    ground.frame(height: Self.skyRise - Self.topFade)
                    LinearGradient(
                        stops: [
                            .init(color: ground, location: 0),
                            .init(color: ground.opacity(0.9), location: 0.45),
                            .init(color: ground.opacity(0.62), location: 0.72),
                            .init(color: ground.opacity(0), location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: Self.topFade + Self.fadeIntoPainting)
                }
            }
        }
        .padding(.top, -Self.skyRise)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The painting, its foot dissolving into the page: blurred more and more towards
    /// the hedge, which runs on below the painting as a blurred reflection and fades out
    /// there over a mist of the hedge's own hue settling into the page's ground. In light
    /// the mist is a pale wash of the hedge, so the dark foot lightens through its colour
    /// rather than through grey; in dark it is the hedge itself, sinking into the black.
    /// The hedge stays nearly whole behind the slot line, which reads in white over it.
    private func painting(_ item: Item) -> some View {
        let ground = Color(.systemBackground)
        // In dark the hedge itself sinks into the black; in light a pale wash of the
        // wine's colours.
        let mist = isDark ? item.scene.hedge : item.scene.mist
        let card = Self.drawnHeight
        let footFade = Self.footFade
        let height = card + footFade
        let at: (CGFloat) -> CGFloat = { $0 / height }
        let landscape = VineyardLandscape(scene: item.scene, layout: .card)
            .frame(height: card)

        return VStack(spacing: 0) {
            ZStack {
                landscape
                blurred(landscape, radius: 4, from: 0.78, to: 0.88)
                blurred(landscape, radius: 10, from: 0.86, to: 0.95)
                blurred(landscape, radius: 20, from: 0.93, to: 1)
            }
            landscape
                .scaleEffect(y: -1)
                .blur(radius: 24, opaque: true)
                .frame(height: footFade, alignment: .top)
                .clipped()
        }
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .black, location: at(card - 34)),
                    .init(color: .black.opacity(0.9), location: at(card - 20)),
                    .init(color: .black.opacity(0.7), location: at(card - 6)),
                    .init(color: .black.opacity(0.46), location: at(card + footFade * 0.2)),
                    .init(color: .black.opacity(0.24), location: at(card + footFade * 0.45)),
                    .init(color: .black.opacity(0.09), location: at(card + footFade * 0.7)),
                    .init(color: .black.opacity(0.02), location: at(card + footFade * 0.9)),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
        )
        .background(
            LinearGradient(
                stops: [
                    .init(color: mist, location: at(card - 40)),
                    .init(color: mist.mix(with: ground, by: 0.3), location: at(card + footFade * 0.25)),
                    .init(color: mist.mix(with: ground, by: 0.7), location: at(card + footFade * 0.6)),
                    .init(color: ground, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
        )
        .frame(height: height, alignment: .top)
    }

    /// The painting blurred, faded in between two heights of it (fractions from the top).
    private func blurred(_ landscape: some View, radius: CGFloat, from: CGFloat, to: CGFloat) -> some View {
        landscape
            .blur(radius: radius, opaque: true)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: from),
                        .init(color: .black, location: to),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            )
    }

    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                Button {
                    withAnimation(.smooth) { selection = item.id }
                } label: {
                    Circle()
                        .fill(item.id == selection ? Color.wine : Color.primary.opacity(0.17))
                        .frame(width: 6.5, height: 6.5)
                        .frame(width: 24, height: 34)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(item.name))
            }
        }
        .frame(height: 36)
        .animation(.smooth, value: selection)
    }
}

/// One page of the carousel, over its painting.
private struct FeaturedWineCard: View {
    let item: FeaturedWineCarousel.Item
    let onTap: () -> Void

    /// The landscape is the same daylight painting in both appearances, so the words
    /// keep their dark inks in both.
    private let ink = Color(hex: 0x43192A)
    private let tagInk = Color(hex: 0x6E1A33)

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .topLeading) {
                bottle
                words
                place
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .frame(height: FeaturedWineCarousel.cardHeight)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("featured-wine")
    }

    private var bottle: some View {
        BottleArtwork(
            style: item.style, producer: item.producer, name: item.name, vintage: item.vintage,
            appellation: item.appellation, classification: item.classification, height: 240
        )
        .background(alignment: .bottom) {
            // Where the bottle stands on the ground.
            Ellipse()
                .fill(Color(hex: 0x260C14).opacity(0.67))
                .frame(width: 50, height: 10)
                .blur(radius: 4)
                .offset(y: 3)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.trailing, 28)
        .padding(.top, 18)
    }

    /// Room kept on the trailing edge for the bottle, so the words run up to it.
    private static let bottleRoom: CGFloat = 112
    /// The gap between the state's capsule and the title: the sun stands high beside
    /// the capsule, so the title rises close under it.
    private static let titleTop: CGFloat = 9
    /// How tall the words may run: they end over the sky, above the far hills, a long
    /// name shrinking to stay there.
    private static let wordsHeight: CGFloat = 192

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            stateTag

            // A long name starts a size smaller, as on the board.
            Text(item.name)
                .font(.system(size: item.name.count > 14 ? 34 : 40, weight: .medium, design: .serif))
                .tracking(-1.6)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
                .padding(.top, Self.titleTop)
                .padding(.bottom, 8)

            if let subtitle = item.subtitle {
                Text(subtitle)
                    .font(.system(size: 15, weight: .medium))
                    .tracking(-0.3)
                    .lineLimit(1)
                    .layoutPriority(1)
            }
        }
        .foregroundStyle(ink)
        // Across the card up to the bottle, whatever the screen's width.
        .frame(maxWidth: .infinity, maxHeight: Self.wordsHeight, alignment: .topLeading)
        .padding(.leading, 23)
        .padding(.trailing, Self.bottleRoom)
        .padding(.top, 23)
    }

    /// The wine's state in a small capsule of frosted light glass, a thin white rim
    /// round it, so it reads over every landscape.
    private var stateTag: some View {
        Label {
            if item.urgent, let year = item.drinkUntil {
                Text("À ouvrir avant \(String(year))")
            } else {
                Text("Prêt à déguster")
            }
        } icon: {
            Image(systemName: "wineglass")
                .font(.system(size: 12, weight: .semibold))
                .opacity(item.urgent ? 1 : 0.75)
        }
        .labelStyle(TagLabelStyle())
        .font(.system(size: 13.5, weight: .semibold))
        .tracking(-0.2)
        .foregroundStyle(tagInk)
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background {
            if item.urgent {
                // Frosted glass the landscape shows through, blurred: the sky tints it,
                // a faint sheen from above instead of a white veil.
                Capsule().fill(.thinMaterial)
                Capsule().fill(
                    LinearGradient(
                        colors: [.white.opacity(0.22), .white.opacity(0.04)],
                        startPoint: .top, endPoint: .bottom))
            } else {
                Capsule().fill(.ultraThinMaterial)
                Capsule().fill(.white.opacity(0.42))
            }
        }
        .overlay {
            Capsule().strokeBorder(.white.opacity(item.urgent ? 0.45 : 0.75), lineWidth: 0.6)
        }
        .shadow(color: Color(hex: 0x3A0F20).opacity(0.1), radius: 4, y: 1)
        .environment(\.colorScheme, .light)
    }

    private var place: some View {
        HStack(spacing: 6) {
            Image(systemName: "mappin.and.ellipse")
            Text(item.placeLine)
        }
        .font(.system(size: 15, weight: .semibold))
        .tracking(-0.15)
        .foregroundStyle(.white)
        .shadow(color: Color(hex: 0x321223).opacity(0.47), radius: 2.5, y: 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .padding(.leading, 23)
        .padding(.bottom, 20)
    }
}

/// The icon and the words of the card's state, close together.
private struct TagLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}

extension FeaturedWineCarousel {
    struct Item: Identifiable, Equatable {
        let id: String
        var beverageType: BeverageType = .wine
        var subtype: BeverageSubtype? = nil
        let color: WineColor?
        /// The producer the bottle's label carries.
        let producer: String?
        let name: String
        let vintage: Int?
        /// The domain under the name, nil when the name is the domain itself.
        var domain: String? = nil
        let urgent: Bool
        let drinkUntil: Int?
        /// The bottle's slot, and its cellar once the household has several.
        let position: String
        var cellarName: String? = nil
        /// How many identical bottles the cellars hold.
        var stock: Int? = nil
        var labelFamily: BottleArtwork.LabelFamily? = nil
        var labelTraits: BottleArtwork.LabelTraits? = nil
        var appellation: String? = nil
        var classification: String? = nil

        var style: BottleArtwork.Style {
            .of(id: id, beverageType: beverageType, subtype: subtype, color: color, family: labelFamily, traits: labelTraits, vintage: vintage)
        }

        var tint: WineTint { WineTint(beverageType: beverageType, subtype: subtype, color: color) }

        /// The landscape the bottle stands in, after what the card knows of its origin.
        var scene: VineyardLandscape.Scene {
            .of(beverageType: beverageType, subtype: subtype, color: color, appellation: appellation, name: name, family: labelFamily)
        }

        /// "Château Margaux · 2015".
        var subtitle: String? {
            let parts = [domain, vintage.map { String($0) }].compactMap(\.self)
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }

        /// "B4 · 3 bouteilles", the cellar's name first once there are several.
        var placeLine: String {
            var parts = [cellarName.map { "\($0) \(position)" } ?? position]
            if let stock, stock > 1 { parts.append(String(localized: "\(stock) bouteilles")) }
            return parts.joined(separator: "  ·  ")
        }
    }
}

#Preview {
    ScrollView {
        FeaturedWineCarousel(
            items: [
                .init(id: "2", color: .red, producer: "Château Margaux", name: "Pavillon Rouge", vintage: 2015, domain: "Château Margaux", urgent: false, drinkUntil: 2034, position: "B4", stock: 3, labelFamily: .chateau, appellation: "Margaux"),
                .init(id: "1", color: .white, producer: "Domaine Roulot", name: "Les Charmes", vintage: 2020, domain: "Domaine Roulot", urgent: true, drinkUntil: 2027, position: "C3", stock: 2, labelFamily: .burgundy, appellation: "Meursault"),
            ],
            onOpen: { _ in }
        )
    }
}
