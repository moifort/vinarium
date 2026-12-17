import SwiftUI

/// The favorites on the home screen, as a shelf scrolled sideways: each wine a bottle
/// leaning on a tall tile of its colour, the vintage in a corner and a heart in the
/// other, the name under it and one line that tells it apart: the domain, else the
/// appellation, else the colour or the kind.
struct FavoriteWineRail: View {
    let items: [HomeWineList.Item]
    var onSeeAll: (() -> Void)?
    var onOpen: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HomeSectionHeader(title: "Mes favoris", onTapped: items.isEmpty ? nil : onSeeAll)
            if items.isEmpty {
                Text("Aucun favori")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 22)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 13) {
                        ForEach(items) { item in
                            FavoriteShelf(item: item) { onOpen(item.wineId) }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, 22, for: .scrollContent)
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

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                stage
                    .padding(.bottom, 9)
                // One line each across the tile's width, cut at the end when long.
                Text(item.name)
                    .font(.system(size: 14, weight: .semibold))
                    .tracking(-0.2)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .allowsTightening(true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let caption = item.caption ?? item.domain {
                    Text(caption)
                        .font(.system(size: 12))
                        .tracking(-0.1)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .allowsTightening(true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 2)
                }
            }
            .frame(width: 148, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(item.name))
        .accessibilityValue(Text(accessibilityValue))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("favorite-wine-shelf")
    }

    /// The line under the name and the vintage, read after the name.
    private var accessibilityValue: String {
        [item.caption ?? item.domain, item.vintage.map { String($0) }]
            .compactMap(\.self)
            .joined(separator: " · ")
    }

    private var stage: some View {
        let shape = RoundedRectangle(cornerRadius: 23, style: .continuous)
        return ZStack(alignment: .topLeading) {
            shape.fill(item.tint.tile)
            // The light falling on the tile from the upper right, and a soft sheen across it.
            shape.fill(
                EllipticalGradient(
                    colors: [Color.white.opacity(0.47), .clear],
                    center: UnitPoint(x: 0.68, y: 0.32),
                    endRadiusFraction: 0.74
                )
            )
            shape.fill(
                LinearGradient(
                    colors: [Color(hex: 0x57302A).opacity(0.19), .clear, .clear, Color(hex: 0x623128).opacity(0.08)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            )
            BottleArtwork(
                style: item.style, producer: item.producer, name: item.name, vintage: item.vintage,
                appellation: item.appellation, classification: item.classification, height: 175
            )
            .rotationEffect(.degrees(10))
            .shadow(color: Color(hex: 0x312120).opacity(0.3), radius: 3, x: 7, y: 8)
            .frame(maxWidth: .infinity)
            .padding(.top, 13)
            if let vintage = item.vintage {
                Text(String(vintage))
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(-0.25)
                    .foregroundStyle(WineTint.tileInk)
                    .padding([.top, .leading], 13)
            }
            Image(systemName: "heart.fill")
                .font(.system(size: 15))
                .foregroundStyle(Color(hex: 0x8B2442))
                .padding([.bottom, .trailing], 13)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .frame(width: 148, height: 201)
        .clipShape(shape)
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
