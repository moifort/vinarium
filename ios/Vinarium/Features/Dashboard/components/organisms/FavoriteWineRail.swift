import SwiftUI

/// Favorites scroll horizontally, two cards at a time.
struct FavoriteWineRail: View {
    let items: [HomeWineList.Item]
    var onSeeAll: (() -> Void)?
    var onOpen: (String) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HomeSectionHeader(title: "Mes favoris", onTapped: items.isEmpty ? nil : onSeeAll)
            if items.isEmpty {
                Text("Aucun favori")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 22)
            } else if typeSize.isAccessibilitySize {
                // In a horizontal lazy stack, the first card fixes the rail height.
                // Give each large caption its own height in the page's scroll view.
                LazyVStack(spacing: 13) {
                    ForEach(items) { item in
                        FavoriteShelf(item: item) { onOpen(item.wineId) }
                    }
                }
                .padding(.horizontal, 20)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 13) {
                        ForEach(items) { item in
                            FavoriteShelf(item: item) { onOpen(item.wineId) }
                                .containerRelativeFrame(.horizontal, count: 2, spacing: 13)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, 20, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
            }
        }
    }
}

/// One favorite on the shelf.
private struct FavoriteShelf: View {
    let item: HomeWineList.Item
    let onTap: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 0) {
                HomeWineArtwork(item: item, favorite: true)
                    .frame(maxHeight: typeSize.isAccessibilitySize ? 260 : nil)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .topLeading) {
                        if let position = item.position, !position.isEmpty {
                            HomeWinePosition(position: position)
                                .opacity(0.9)
                                .padding(13)
                        }
                    }
                    .overlay(alignment: .bottomLeading) {
                        if !typeSize.isAccessibilitySize { caption }
                    }
                if typeSize.isAccessibilitySize { caption.fixedSize(horizontal: false, vertical: true) }
            }
            .background { HomeWineBackdrop(tint: item.tint) }
            .clipShape(.rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("favorite-wine-shelf")
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.name)
                .font(.callout.weight(.semibold))
                .tracking(-0.4)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .allowsTightening(true)
            if let subtitle = item.subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .tracking(-0.2)
                    .opacity(0.78)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .allowsTightening(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 13)
        .padding(.bottom, 13)
    }
}

/// Diffuse highlights sampled from the wine's colour. The lower edge returns
/// to the ground colour, keeping the caption legible without a separate footer.
struct HomeWineBackdrop: View {
    let tint: WineTint
    var square = false
    @Environment(\.colorScheme) private var colorScheme

    private var colors: (ground: UInt32, wine: UInt32, light: UInt32, rim: UInt32) {
        switch (tint, colorScheme) {
        case (.red, .dark): (0x321C25, 0x963338, 0xF3B4A1, 0x661A2C)
        case (.white, .dark): (0x383732, 0xB9AE76, 0xF9F8D4, 0x70663A)
        case (.rosé, .dark): (0x422724, 0xC37557, 0xFBD7B6, 0x85432D)
        case (_, .dark): (0x3E342A, 0xD7AD6C, 0xFFF0C8, 0x65492E)
        case (.red, _): (square ? 0xDCC4C1 : 0xD7BFBB, 0xB45B50, 0xFFF4EA, 0xB97977)
        case (.white, _): (square ? 0xE3E3CE : 0xE0E1CE, 0xD8C780, 0xFFFFF6, 0xC7C594)
        case (.rosé, _): (square ? 0xF1D8CE : 0xF0D7CA, 0xED9874, 0xFFFCF0, 0xE6A184)
        default: (0xE9DFD0, 0xF2C583, 0xFFFDF1, 0xE9C99C)
        }
    }

    var body: some View {
        let palette = colors
        let dark = colorScheme == .dark
        ZStack {
            Color(hex: palette.ground)
            if square {
                let sun = UnitPoint(x: 0.77, y: 0.13)
                let bottle = UnitPoint(x: 0.32, y: 0.4)
                EllipticalGradient(
                    colors: [Color(hex: palette.light).opacity(dark ? 0.17 : 0.9), .clear],
                    center: sun, endRadiusFraction: 0.75
                )
                .scaleEffect(x: 1, y: 0.84 / 0.75, anchor: sun)
                EllipticalGradient(
                    colors: [Color(hex: palette.wine).opacity(wineOpacity), .clear],
                    center: bottle, endRadiusFraction: 0.66
                )
                .scaleEffect(x: 1, y: 0.8 / 0.66, anchor: bottle)
            } else {
                glow(palette.rim, x: 0.15, y: dark ? 0.78 : 0.88)
                glow(palette.wine, x: 0.34, y: dark ? 0.5 : 0.57)
                glow(palette.light, x: 0.68, y: dark ? 0.21 : 0.25)
            }
        }
    }

    private var wineOpacity: Double {
        switch (tint, colorScheme) {
        case (.red, .dark): 0.77
        case (_, .dark): 0.63
        case (.red, _): 0.53
        case (.white, _): 0.81
        default: 0.67
        }
    }

    private func glow(_ color: UInt32, x: CGFloat, y: CGFloat) -> EllipticalGradient {
        EllipticalGradient(
            colors: [Color(hex: color).opacity(0.8), Color(hex: color).opacity(0.43), Color(hex: color).opacity(0.1), .clear],
            center: UnitPoint(x: x, y: y), endRadiusFraction: 0.72
        )
    }
}

#Preview {
    VStack(spacing: 30) {
        FavoriteWineRail(items: DashboardPage.Content.sample.favorites, onSeeAll: {}, onOpen: { _ in })
        FavoriteWineRail(items: [], onOpen: { _ in })
        FavoriteWineRail(
            items: [
                .init(id: "l1", wineId: "l1", color: .red, producer: "Château Pichon Longueville Comtesse de Lalande", name: "Réserve de la Comtesse de Lalande", vintage: 2016, domain: "Château Pichon Longueville Comtesse de Lalande", position: "A2", labelFamily: .chateau),
            ] + DashboardPage.Content.sample.favorites,
            onSeeAll: {},
            onOpen: { _ in }
        )
    }
}
