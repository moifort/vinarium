import SwiftUI

/// The wines ready to open, a page each across the whole width, swiped through: the
/// bottle standing in a photograph of its region's vineyards (another drink in the
/// painted one), the wine's name large in a serif, the domain and the vintage, then
/// under them a small map of the cellar with the bottle's slot lit, the slot and how
/// many bottles wait there, and the wine's state in an outlined tag ("PRÊT À DÉGUSTER"). Under the card a
/// white "Voir la fiche" pill and a round glass heart, empty to add the wine to the
/// favourites, full to take it off.
/// The landscape is the whole top of the home: its sky runs unbroken from the top of the
/// screen, under the figures and the status bar, down to the horizon, and the section
/// ends on the landscape's own ground, a hard edge before what follows. A tap on the card
/// opens the wine too; dots on the ground say which one is shown.
struct FeaturedWineCarousel: View {
    let items: [Item]
    var onOpen: (String) -> Void
    /// Asks to add the wine to the favourites, or to take it off when it is one.
    var onFavorite: (Item) -> Void = { _ in }

    @State private var selection: String?

    static let cardHeight: CGFloat = 258
    /// Where the painting starts above the card: the top of the screen when the home
    /// opens, so its sky runs under the figures and the status bar.
    static let paintingAbove: CGFloat = 133
    /// The painting's sky carried on above it, for a pull past the top.
    static let skyAbove: CGFloat = 600
    /// The room between the card and its buttons, and the buttons' row.
    static let actionsLift: CGFloat = 11
    static let actionsHeight: CGFloat = 49
    /// The room between the buttons and the dots, the dots' own row, and the ground
    /// under them down to the section's edge.
    private static let dotsLift: CGFloat = 10
    private static let dotsHeight: CGFloat = 35
    private static let dotsFoot: CGFloat = 8
    /// The section from the top of the screen down to its edge: the painting, then its
    /// ground carried on under the buttons and the dots.
    static let sectionHeight: CGFloat = paintingAbove + cardHeight + actionsLift + actionsHeight + dotsLift + dotsHeight + dotsFoot
    private static let pageHeight: CGFloat = cardHeight + actionsLift + actionsHeight

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(items) { item in
                        FeaturedWinePage(
                            item: item,
                            onOpen: { onOpen(item.id) },
                            onFavorite: { onFavorite(item) }
                        )
                            .containerRelativeFrame(.horizontal)
                            .coordinateSpace(.named(Self.pageSpace))
                            .background(alignment: .top) { Self.backdrop(item) }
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
            .frame(height: Self.pageHeight)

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

    /// The coordinate space of one page, where its state's tag finds its landscape.
    static let pageSpace = "featured-wine-page"

    /// A page's landscape from the top of the screen to the section's edge, its sky
    /// carried on above for a pull past the top, set where it stands behind the page.
    static func backdrop(_ item: Item) -> some View {
        FeaturedWineLandscape(item: item)
            .padding(.top, -(skyAbove + paintingAbove))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// A solid white capsule marks the selected wine among the translucent dots.
    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let selected = item.id == selection
                Button {
                    withAnimation(.smooth) { selection = item.id }
                } label: {
                    Capsule()
                        .fill(.white.opacity(selected ? 1 : 0.44))
                        .frame(width: selected ? 24 : 7, height: 7)
                        .padding(.horizontal, 5)
                        .frame(height: 36)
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

/// A page's landscape, its sky first. The photograph's own sky runs on above it with the colour it has at its
/// top, so a pull past the top meets no seam.
private struct FeaturedWineLandscape: View {
    let item: FeaturedWineCarousel.Item

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let photo = item.photo {
            VStack(spacing: 0) {
                VineyardPhoto.skyAbove(photo, dark: colorScheme == .dark)
                    .frame(height: FeaturedWineCarousel.skyAbove - VineyardPhoto.homeLead)
                VineyardPhoto(entry: photo, layout: .home(item.beverageType, item.subtype))
                    .frame(height: FeaturedWineCarousel.sectionHeight + VineyardPhoto.homeLead)
            }
        } else {
            VStack(spacing: 0) {
                item.scene.homeSky(dark: colorScheme == .dark)
                    .frame(height: FeaturedWineCarousel.skyAbove)
                VineyardLandscape(scene: item.scene, layout: .card)
                    .frame(height: HomePainter.height)
                // The ground carried on under the buttons and the dots.
                HomePainter.ground(of: item.scene.region)
                    .frame(height: FeaturedWineCarousel.sectionHeight - HomePainter.height)
            }
        }
    }
}

/// One page of the carousel: the card, then its two buttons centred under it.
private struct FeaturedWinePage: View {
    let item: FeaturedWineCarousel.Item
    let onOpen: () -> Void
    let onFavorite: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            FeaturedWineCard(item: item, onTap: onOpen)
            HStack(spacing: 12) {
                openButton
                favoriteButton
            }
            .padding(.top, FeaturedWineCarousel.actionsLift)
            .frame(height: FeaturedWineCarousel.actionsLift + FeaturedWineCarousel.actionsHeight, alignment: .bottom)
        }
    }

    /// The white pill that opens the wine.
    private var openButton: some View {
        Button(action: onOpen) {
            Text("Voir la fiche")
                .font(.system(size: 17, weight: .semibold))
                .tracking(-0.42)
                .foregroundStyle(Color(hex: 0x121014))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 18)
                .frame(minWidth: 169, minHeight: FeaturedWineCarousel.actionsHeight)
                .background(Capsule().fill(Color(hex: 0xFAFAFA)))
                .shadow(color: .black.opacity(0.07), radius: 3, y: 2)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("featured-wine-open")
    }

    /// A round glass button: an empty heart while the wine is not a favourite, a full
    /// one once it is. Either way a confirmation asks first.
    private var favoriteButton: some View {
        Button(action: onFavorite) {
            Image(systemName: item.isFavorite ? "heart.fill" : "heart")
                .font(.system(size: 21, weight: .medium))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(.white)
                .frame(width: FeaturedWineCarousel.actionsHeight, height: FeaturedWineCarousel.actionsHeight)
                .background {
                    Circle().fill(.ultraThinMaterial)
                    Circle().fill(LinearGradient(
                        colors: [.white.opacity(0.2), .white.opacity(0.12)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                }
                .overlay { Circle().strokeBorder(.white.opacity(0.22), lineWidth: 0.8) }
                .environment(\.colorScheme, .dark)
                .shadow(color: Color(hex: 0x190B20).opacity(0.1), radius: 4, y: 3)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(item.isFavorite ? "Retirer des favoris" : "Ajouter aux favoris"))
        .accessibilityIdentifier("featured-wine-favorite")
    }
}

/// The card of a page, over its painting.
private struct FeaturedWineCard: View {
    let item: FeaturedWineCarousel.Item
    let onTap: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    private var isDark: Bool { colorScheme == .dark }

    /// Dark words over the day, white ones over the dusk.
    private var ink: Color { isDark ? .white : Color(hex: 0x421B2A) }
    /// The state's tag: bordeaux over the day, white over the dusk.
    private var tagInk: Color { isDark ? .white : Color(hex: 0x692037) }

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .topLeading) {
                bottle
                words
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
        .frame(width: 80)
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
    private var bottleRoom: CGFloat {
        // The bottle's axis stays 68 points from the trailing edge even on a wide decanter.
        return max(108, 68 + item.style.outline.width * 0.4 + 8)
    }
    /// The gap between the slot and the state's tag under it.
    private static let tagTop: CGFloat = 11
    /// The badge, a four-point gap and the cellar name, aligned with the grid.
    private static let placeHeight: CGFloat = 42
    /// How tall the words may run, the tag under them included.
    private static let wordsHeight: CGFloat = 236

    private var words: some View {
        let size: CGFloat = item.name.count >= 14 ? 36 : 39
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                // A long name starts a size smaller, then shrinks to hold on one line down
                // to 32 points before it wraps.
                ViewThatFits(in: .horizontal) {
                    name(size: size).lineLimit(1).minimumScaleFactor(32 / size)
                    name(size: 32).lineLimit(3).minimumScaleFactor(0.8)
                }
                .padding(.bottom, 8)

                if let subtitle = item.subtitle {
                    Text(subtitle)
                        .font(.system(size: 15, weight: .medium))
                        .tracking(-0.3)
                        .lineLimit(1)
                        .layoutPriority(1)
                }

                place
                    .padding(.top, 7)
            }
            .shadow(color: isDark ? Color(hex: 0x241531).opacity(0.39) : .clear, radius: 2.5, y: 1)

            OutlinedTag(text: stateText, ink: tagInk, groundSpace: FeaturedWineCarousel.pageSpace) {
                FeaturedWineCarousel.backdrop(item)
            }
            .padding(.top, Self.tagTop)
        }
        .foregroundStyle(ink)
        // Across the card up to the bottle, whatever the screen's width.
        .frame(maxWidth: .infinity, maxHeight: Self.wordsHeight, alignment: .topLeading)
        .padding(.leading, 23)
        .padding(.trailing, bottleRoom)
        .padding(.top, 5)
    }

    private func name(size: CGFloat) -> some View {
        Text(item.name)
            .font(.system(size: size, weight: .medium, design: .serif))
            .tracking(-1.55)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The wine's state: the year to open it by when time runs short.
    private var stateText: String {
        if item.urgent, let year = item.drinkUntil {
            String(localized: "À ouvrir avant \(String(year))")
        } else {
            String(localized: "Prêt à déguster")
        }
    }

    @ViewBuilder
    private var place: some View {
        if item.hasSlot { slotPlace } else { openPlace }
    }

    /// A cellar without slots: its icon, its name, and how many when there are several.
    private var openPlace: some View {
        HStack(spacing: 9) {
            Image(systemName: "square.stack.3d.up")
                .font(.system(size: 22, weight: .medium))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.cellarDisplayName ?? String(localized: "Cave"))
                if let stock = item.stock, stock > 1 {
                    Text("\(stock) bouteilles")
                }
            }
            .font(.system(size: 15, weight: .medium))
            .tracking(-0.24)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .frame(height: Self.placeHeight)
    }

    private var slotPlace: some View {
        HStack(spacing: 8) {
            if let rows = item.cellarRows, rows > 0, let cols = item.cellarCols, cols > 0, let slot = item.slot {
                CellarSlotMap(
                    rows: rows, cols: cols, row: slot.row, col: slot.col,
                    style: .line(ink: ink, dark: isDark, height: Self.placeHeight)
                )
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    HomeWinePosition(position: .slot(item.position))
                        .fixedSize()
                    if let stock = item.stock, stock > 1 {
                        Text(verbatim: "·").accessibilityHidden(true)
                        Text("\(stock) bouteilles")
                    }
                }
                Spacer(minLength: 0)
                Text(verbatim: item.cellarDisplayName ?? String(localized: "Cave"))
                    // Align the letters with the bottom dots, allowing for the font’s descenders.
                    .offset(y: 2)
            }
            .font(.system(size: 15, weight: .medium))
            .tracking(-0.24)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .frame(height: Self.placeHeight)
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
        /// The bottle’s slot and its own cellar, even for a single-cellar household.
        let position: String
        /// False in a cellar without slots: the card gives the cellar's name alone.
        var hasSlot = true
        var cellarName: String? = nil
        var hasMultipleCellars = false
        /// The size of the bottle's cellar, to draw the slot in its grid.
        var cellarRows: Int? = nil
        var cellarCols: Int? = nil
        var isFavorite: Bool = false
        /// How many identical bottles the cellars hold.
        var stock: Int? = nil
        var labelFamily: BottleArtwork.LabelFamily? = nil
        var labelTraits: BottleArtwork.LabelTraits? = nil
        var appellation: String? = nil
        var region: String? = nil
        var country: String? = nil
        var classification: String? = nil

        /// The same photograph as on the detail page.
        var photo: BeverageArtwork.Landscape? {
            VineyardAtlas.photo(
                beverageType: beverageType, subtype: subtype,
                country: country, appellation: appellation, region: region
            )
        }

        var style: BottleArtwork.Style {
            .of(id: id, beverageType: beverageType, subtype: subtype, color: color, family: labelFamily, traits: labelTraits, vintage: vintage)
        }

        var tint: WineTint { WineTint(beverageType: beverageType, subtype: subtype, color: color) }

        /// The landscape the bottle stands in, after what the card knows of its origin.
        var scene: VineyardLandscape.Scene {
            .of(beverageType: beverageType, subtype: subtype, color: color, appellation: appellation, name: name, family: labelFamily)
        }

        /// "Château Margaux · 2015" for wine or "Cidre · Bretagne" for other drinks.
        var subtitle: String? {
            if beverageType != .wine {
                let kind = beverageType.kindLabel(subtype)
                let origin = [region, country].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .first { !$0.isEmpty }
                return origin.map { "\(kind) · \($0)" } ?? kind
            }
            let parts = [domain, vintage.map { String($0) }].compactMap(\.self)
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }

        /// The slot as a row and a column counted from zero, "B4" being the second row's
        /// fourth slot; nil when the position does not read as one.
        var slot: (row: Int, col: Int)? {
            let letters = position.prefix { $0.isLetter }
            guard letters.count == 1, let letter = letters.first?.asciiValue,
                  letter >= 65, letter <= 90,
                  let col = Int(position.dropFirst()), col >= 1
            else { return nil }
            return (Int(letter) - 65, col - 1)
        }

        var cellarDisplayName: String? {
            if let cellarName, !cellarName.isEmpty { return cellarName }
            return cellarRows == nil ? nil : String(localized: "Cave principale")
        }
    }
}

#Preview {
    ScrollView {
        FeaturedWineCarousel(
            items: [
                .init(id: "2", color: .red, producer: "Château Margaux", name: "Pavillon Rouge", vintage: 2015, domain: "Château Margaux", urgent: false, drinkUntil: 2034, position: "B4", cellarRows: 5, cellarCols: 6, stock: 3, labelFamily: .chateau, appellation: "Margaux", region: "Bordeaux", country: "France"),
                .init(id: "1", color: .white, producer: "Domaine Roulot", name: "Les Charmes", vintage: 2020, domain: "Domaine Roulot", urgent: true, drinkUntil: 2027, position: "C3", cellarName: "Cave du bas", cellarRows: 5, cellarCols: 6, isFavorite: true, stock: 2, labelFamily: .burgundy, appellation: "Meursault"),
            ],
            onOpen: { _ in }
        )
    }
}
