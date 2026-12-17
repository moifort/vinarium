import SwiftUI

/// The latest additions, with the slot in the top trailing corner.
struct HomeWineList: View {
    let title: LocalizedStringKey
    let items: [Item]
    /// Shown in place of the rows when there are none.
    var emptyMessage: LocalizedStringKey
    var onSeeAll: (() -> Void)?
    var onOpen: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HomeSectionHeader(title: title, onTapped: items.isEmpty ? nil : onSeeAll)
            if items.isEmpty {
                Text(emptyMessage)
                    .font(.system(size: 15))
                    .foregroundStyle(Color(light: 0x68656C, dark: 0xB4B2B7))
                    .padding(.horizontal, 22)
            } else {
                VStack(spacing: 9) {
                    ForEach(items) { item in
                        HomeWineRow(item: item) { onOpen(item.wineId) }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }
}

/// One wine of the list.
private struct HomeWineRow: View {
    let item: HomeWineList.Item
    let onTap: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 0) {
                HomeWineArtwork(item: item)
                    .frame(width: 72, height: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .font(.body.weight(.semibold))
                        .tracking(-0.45)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    if let subtitle = item.subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .tracking(-0.25)
                            .foregroundStyle(Color(light: 0x68656C, dark: 0xB4B2B7))
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.top, 10)
                .padding(.bottom, 9)
                if let position = item.position, !position.isEmpty {
                    HomeWinePosition(position: position)
                        .foregroundStyle(Color(light: 0x5D5A5F, dark: 0xB4B2B7))
                        .padding(.leading, 8)
                        .padding(.top, 10)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
            }
            .padding(.trailing, 10)
            .background {
                let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                shape.fill(Color(light: 0xF6F5F6, dark: 0x19191B))
                shape.fill(RadialGradient(
                    colors: [item.tint.tile.opacity(colorScheme == .dark ? 0.27 : 0.67), .clear],
                    center: UnitPoint(x: 0.08, y: 0.52), startRadius: 0, endRadius: 100
                ))
                shape.strokeBorder(.primary.opacity(0.04), lineWidth: 1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(item.identifier ?? "home-wine-row")
    }
}

extension HomeWineList {
    struct Item: Identifiable, Equatable {
        /// The row's own id: a wine may come back in one list.
        let id: String
        let wineId: String
        var beverageType: BeverageType = .wine
        var subtype: BeverageSubtype? = nil
        let color: WineColor?
        /// The producer the bottle's label carries.
        let producer: String?
        let name: String
        let vintage: Int?
        /// The domain under the name, nil when the name is the domain itself.
        var domain: String? = nil
        /// The one line under a favourite's name, when it differs from the domain.
        var caption: String? = nil
        /// The slot, nil when the wine is out of the cellar.
        var position: String? = nil
        var labelFamily: BottleArtwork.LabelFamily? = nil
        var labelTraits: BottleArtwork.LabelTraits? = nil
        var appellation: String? = nil
        var classification: String? = nil
        /// For the interface tests: what kind of row it is.
        var identifier: String? = nil

        var style: BottleArtwork.Style {
            .of(id: wineId, beverageType: beverageType, subtype: subtype, color: color, family: labelFamily, traits: labelTraits, vintage: vintage)
        }

        var tint: WineTint { WineTint(beverageType: beverageType, subtype: subtype, color: color) }

        var subtitle: String? {
            let parts = [caption ?? domain, vintage.map { String($0) }].compactMap(\.self)
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 24) {
            HomeWineList(
                title: "Ajouts récents",
                items: [
                    .init(id: "1", wineId: "1", color: .white, producer: "Domaine Roulot", name: "Les Charmes", vintage: 2020, domain: "Domaine Roulot", position: "C3", labelFamily: .burgundy),
                    .init(id: "2", wineId: "2", color: .white, producer: "Pierre Péters", name: "Blanc de Blancs", vintage: 2017, domain: "Pierre Péters", position: "E1", labelFamily: .champagne),
                    .init(id: "3", wineId: "3", color: .rosé, producer: "Domaine Tempier", name: "Bandol Rosé", vintage: 2023, domain: "Domaine Tempier", position: "B1", labelFamily: .provence),
                ],
                emptyMessage: "Aucun vin",
                onSeeAll: {},
                onOpen: { _ in }
            )
            HomeWineList(title: "Mes favoris", items: [], emptyMessage: "Aucun favori", onOpen: { _ in })
        }
    }
}
