import SwiftUI

/// The wines ready to open, one card each, swiped through: the bottle standing in a
/// painted vineyard at the golden hour, its state over it ("Prêt à déguster"), the
/// wine's name large in a serif, the domain and the vintage, and at the foot the slot
/// and how many bottles wait there. A tap opens the wine; dots under the cards say
/// which one is shown.
struct FeaturedWineCarousel: View {
    let items: [Item]
    var onOpen: (String) -> Void

    @State private var selection: String?

    static let cardHeight: CGFloat = 280

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $selection) {
                ForEach(items) { item in
                    FeaturedWineCard(item: item) { onOpen(item.id) }
                        .padding(.horizontal, 18)
                        .tag(Optional(item.id))
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: Self.cardHeight)

            if items.count > 1 {
                dots
            }
        }
        .onAppear { selection = selection ?? items.first?.id }
        .onChange(of: items.map(\.id)) { _, ids in
            if let selection, ids.contains(selection) { return }
            selection = ids.first
        }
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

/// One card of the carousel.
private struct FeaturedWineCard: View {
    let item: FeaturedWineCarousel.Item
    let onTap: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var ink: Color { colorScheme == .dark ? Color.white : Color(hex: 0x43192A) }
    private var tagInk: Color { colorScheme == .dark ? Color(hex: 0xFFC2D6) : Color(hex: 0x86273E) }

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .topLeading) {
                VineyardLandscape(palette: item.tint.landscape, layout: .card)
                if colorScheme == .dark {
                    // The night sky darkened behind the words, so they keep their contrast.
                    LinearGradient(
                        colors: [Color(hex: 0x160A2E).opacity(0.32), .clear],
                        startPoint: .topLeading, endPoint: UnitPoint(x: 0.75, y: 0.75)
                    )
                }
                bottle
                words
                place
            }
            .frame(maxWidth: .infinity)
            .frame(height: FeaturedWineCarousel.cardHeight)
            .clipShape(.rect(cornerRadius: 31, style: .continuous))
            .contentShape(.rect(cornerRadius: 31, style: .continuous))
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

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label {
                if item.urgent, let year = item.drinkUntil {
                    Text("À ouvrir avant \(String(year))")
                } else {
                    Text("Prêt à déguster")
                }
            } icon: {
                Image(systemName: "wineglass")
            }
            .labelStyle(TagLabelStyle())
            .font(.system(size: 14, weight: .semibold))
            .tracking(-0.2)
            .foregroundStyle(tagInk)

            Text(item.name)
                .font(.system(size: 40, weight: .medium, design: .serif))
                .tracking(-1.6)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 13)
                .padding(.bottom, 8)

            if let subtitle = item.subtitle {
                Text(subtitle)
                    .font(.system(size: 15, weight: .medium))
                    .tracking(-0.3)
                    .lineLimit(1)
                    .shadow(color: colorScheme == .dark ? Color(hex: 0x140514).opacity(0.8) : .clear, radius: 2.5, y: 1)
            }
        }
        .foregroundStyle(ink)
        // Short of the sun and the bottle on the right.
        .frame(maxWidth: 195, alignment: .leading)
        .padding(.leading, 23)
        .padding(.top, 23)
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
