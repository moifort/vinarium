import SwiftUI

/// A short list of wines on the home screen, under its title: each row the bottle on
/// a small tile of the wine's colour, the name, the domain and the vintage, then the
/// slot and a chevron. Hairlines between the rows, from the words on. The title, with
/// its chevron, opens the whole list when there is one.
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
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 22)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        HomeWineRow(item: item, isFirst: index == 0) { onOpen(item.wineId) }
                    }
                }
                .padding(.horizontal, 22)
            }
        }
    }
}

/// One wine of the list.
private struct HomeWineRow: View {
    let item: HomeWineList.Item
    let isFirst: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                tile
                HStack(spacing: 5) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(item.name)
                            .font(.system(size: 17.5, weight: .semibold))
                            .tracking(-0.48)
                            .lineLimit(1)
                        if let subtitle = item.subtitle {
                            Text(subtitle)
                                .font(.system(size: 14.5))
                                .tracking(-0.25)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let position = item.position {
                        Text(position)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.trailing, 3)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .frame(minHeight: 86)
                .overlay(alignment: .top) {
                    if !isFirst {
                        Rectangle().fill(Color(.separator)).frame(height: 1 / 3)
                    }
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(item.identifier ?? "home-wine-row")
    }

    private var tile: some View {
        RoundedRectangle(cornerRadius: 15, style: .continuous)
            .fill(item.tint.tile)
            .frame(width: 56, height: 66)
            .overlay(alignment: .top) {
                BottleArtwork(
                    style: item.style, producer: item.producer, name: item.name, vintage: item.vintage,
                    appellation: item.appellation, classification: item.classification, height: 60
                )
                .padding(.top, 3)
            }
            .clipShape(.rect(cornerRadius: 15, style: .continuous))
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
            let parts = [domain, vintage.map { String($0) }].compactMap(\.self)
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
