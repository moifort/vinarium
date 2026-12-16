import SwiftUI

/// The wines ready to open, a page each across the whole width, swiped through: the
/// bottle standing in its region's painted landscape, its state over it ("Prêt à
/// déguster"), the wine's name large in a serif, the domain and the vintage, and at the
/// foot the slot and how many bottles wait there. The painting is the whole top of the
/// home: its sky runs unbroken from the top of the screen, under the figures and the
/// status bar, down to the horizon, and the section ends on the painting's own ground,
/// a hard edge before what follows. A tap opens the wine; dots on the ground say which
/// one is shown.
struct FeaturedWineCarousel: View {
    let items: [Item]
    var onOpen: (String) -> Void

    @State private var selection: String?

    static let cardHeight: CGFloat = 290
    /// Where the painting starts above the card: the top of the screen when the home
    /// opens, so its sky runs under the figures and the status bar.
    static let paintingAbove: CGFloat = 133
    /// The painting's sky carried on above it, for a pull past the top.
    private static let skyAbove: CGFloat = 600
    /// The room between the card and the dots, the dots' own row, and the ground under
    /// them down to the painting's edge.
    private static let dotsLift: CGFloat = 21
    private static let dotsHeight: CGFloat = 35
    private static let dotsFoot: CGFloat = HomePainter.height - paintingAbove - cardHeight - dotsLift - dotsHeight

    @Environment(\.colorScheme) private var colorScheme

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
            // The paintings run up under the figures and the bar, past the pager's frame.
            .scrollClipDisabled()
            .frame(height: Self.cardHeight)

            // The dots on the painting's ground; a single wine keeps the same room.
            Color.clear.frame(height: Self.dotsLift)
            if items.count > 1 {
                dots
            } else {
                Color.clear.frame(height: Self.dotsHeight)
            }
            Color.clear.frame(height: Self.dotsFoot)
        }
        .onAppear { selection = selection ?? items.first?.id }
        .onChange(of: items.map(\.id)) { _, ids in
            if let selection, ids.contains(selection) { return }
            selection = ids.first
        }
    }

    /// A page's painting from the top of the screen to the section's edge, its sky
    /// carried on above for a pull past the top.
    private func backdrop(_ item: Item) -> some View {
        VStack(spacing: 0) {
            item.scene.homeSky(dark: colorScheme == .dark)
                .frame(height: Self.skyAbove)
            VineyardLandscape(scene: item.scene, layout: .card)
                .frame(height: HomePainter.height)
        }
        .padding(.top, -(Self.skyAbove + Self.paintingAbove))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The shown wine's dot white and drawn out, the others translucent.
    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let selected = item.id == selection
                Button {
                    withAnimation(.smooth) { selection = item.id }
                } label: {
                    Capsule()
                        .fill(.white.opacity(selected ? 1 : 0.44))
                        .frame(width: selected ? 23 : 7, height: 7)
                        .frame(width: selected ? 37 : 21, height: 36)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(item.name))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .frame(height: Self.dotsHeight)
        .animation(.smooth(duration: 0.24), value: selection)
    }
}

/// One page of the carousel, over its painting.
private struct FeaturedWineCard: View {
    let item: FeaturedWineCarousel.Item
    let onTap: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    private var isDark: Bool { colorScheme == .dark }

    /// Dark words over the day, white ones over the dusk.
    private var ink: Color { isDark ? .white : Color(hex: 0x421B2A) }
    private let tagInk = Color(hex: 0x692037)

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
                .fill(Color(hex: 0x170D1D).opacity(0.73))
                .frame(width: 48, height: 8)
                .blur(radius: 3)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.trailing, 28)
        .padding(.top, 18)
    }

    /// Room kept on the trailing edge for the bottle, so the words run up to it.
    private static let bottleRoom: CGFloat = 108
    /// The gap between the state's capsule and the title.
    private static let titleTop: CGFloat = 7
    /// How tall the words may run: they end over the sky, above the far hills.
    private static let wordsHeight: CGFloat = 192

    private var words: some View {
        let size: CGFloat = item.name.count >= 14 ? 36 : 39
        return VStack(alignment: .leading, spacing: 0) {
            stateTag

            // A long name starts a size smaller, then shrinks to hold on one line down
            // to 32 points before it wraps.
            ViewThatFits(in: .horizontal) {
                name(size: size).lineLimit(1).minimumScaleFactor(32 / size)
                name(size: 32).lineLimit(3).minimumScaleFactor(0.8)
            }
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
        .shadow(color: isDark ? Color(hex: 0x241531).opacity(0.39) : .clear, radius: 2.5, y: 1)
        // Across the card up to the bottle, whatever the screen's width.
        .frame(maxWidth: .infinity, maxHeight: Self.wordsHeight, alignment: .topLeading)
        .padding(.leading, 23)
        .padding(.trailing, Self.bottleRoom)
        .padding(.top, 24)
    }

    private func name(size: CGFloat) -> some View {
        Text(item.name)
            .font(.system(size: size, weight: .medium, design: .serif))
            .tracking(-1.55)
            .fixedSize(horizontal: false, vertical: true)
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
                .font(.system(size: 12.5, weight: .semibold))
        }
        .labelStyle(TagLabelStyle())
        .font(.system(size: 13.5, weight: .semibold))
        .tracking(-0.23)
        .foregroundStyle(tagInk)
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background {
            Capsule().fill(.ultraThinMaterial)
            Capsule().fill(.white.opacity(isDark ? 0.65 : 0.45))
        }
        .overlay {
            Capsule().strokeBorder(.white.opacity(0.73), lineWidth: 0.65)
        }
        .shadow(color: Color(hex: 0x361423).opacity(0.08), radius: 2.5, y: 1)
        .environment(\.colorScheme, .light)
    }

    private var place: some View {
        HStack(spacing: 6) {
            Image(systemName: "mappin.and.ellipse")
            Text(item.placeLine)
        }
        .font(.system(size: 15, weight: .semibold))
        .tracking(-0.2)
        .foregroundStyle(.white)
        .shadow(color: Color(hex: 0x271324).opacity(0.74), radius: 2, y: 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .padding(.leading, 23)
        .padding(.bottom, 19)
    }
}

/// The icon and the words of the card's state, close together.
private struct TagLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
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
