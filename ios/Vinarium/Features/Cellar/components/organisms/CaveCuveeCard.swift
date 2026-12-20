import SwiftUI

/// One wine of the cave as a card: the label close up, as on the home, with a red
/// "× 9" running off its edge, the name over the label's blur, and where its bottles
/// stand. A small cellar seen alone draws its plan on the label's right; across
/// several cellars, or in a large reserve, each cellar gets a line under the label.
/// A reserve's line unfolds the card into the reserve's map.
struct CaveCuveeCard: View {
    let item: Item
    /// The cave shows one cellar: its name is the title, the card does not repeat it.
    var singleCellar = false
    var onOpen: (String) -> Void = { _ in }
    var onUnfold: (String) -> Void = { _ in }
    var onTakeOut: () -> Void = {}

    struct Item: Identifiable, Equatable {
        /// The cuvée's key.
        let id: String
        /// The bottle the card opens.
        let wineId: String
        let artwork: HomeWineList.Item
        let title: String
        let subtitle: String?
        let count: Int
        /// Every cellar holding the wine, in the household's order.
        let stocks: [CellarStock]
        /// The bottles of each large reserve, by cellar id, for its unfolded map.
        let reserves: [String: CaveReserveMap.Reserve]
    }

    /// A small cellar seen alone draws its plan on the label.
    private var planOnLabel: CellarStock? {
        guard singleCellar, item.stocks.count == 1, let stock = item.stocks.first,
              case .dots = stock.plan else { return nil }
        return stock
    }

    var body: some View {
        VStack(spacing: 0) {
            Button { onOpen(item.wineId) } label: {
                HomeWineCard(
                    item: item.artwork, title: item.title, subtitle: item.subtitle,
                    tag: .count(item.count), titleLines: 1,
                    bottomRadius: planOnLabel == nil ? 0 : 16
                )
                .overlay(alignment: .topTrailing) {
                    if let stock = planOnLabel {
                        VStack(alignment: .trailing, spacing: 7) {
                            CellarPlan(plan: stock.plan, size: .list)
                            positions(stock.positions, shown: 2)
                        }
                        .padding(.top, 44)
                        .padding(.trailing, 11)
                        .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(accessibilityText))
            .accessibilityIdentifier("cave-card-\(item.wineId)")
            .contextMenu {
                Button("Sortir de la cave", systemImage: "arrow.up.circle", action: onTakeOut)
            }

            if planOnLabel == nil {
                VStack(spacing: 0) {
                    ForEach(Array(item.stocks.enumerated()), id: \.element.id) { index, stock in
                        if index > 0 { Divider().padding(.horizontal, 12) }
                        line(stock)
                    }
                }
                .padding(.vertical, 3)
                .background(Color(.secondarySystemBackground))
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 16, bottomTrailingRadius: 16, style: .continuous))
            }
        }
    }

    @ViewBuilder
    private func line(_ stock: CellarStock) -> some View {
        switch stock.plan {
        case .zones:
            Button { onUnfold(stock.id) } label: {
                VStack(alignment: .leading, spacing: 8) {
                    if !singleCellar { name(stock) }
                    CellarPlan(plan: stock.plan)
                    positions(stock.positions, shown: 3)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: ([stock.name] + stock.positions).joined(separator: ", ")))
            .accessibilityHint(Text("Déplier la réserve"))
            .accessibilityIdentifier("cave-reserve-\(item.wineId)-\(stock.id)")
        case .dots, .pin:
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    name(stock)
                    positions(stock.positions, shown: 2)
                }
                Spacer(minLength: 0)
                CellarPlan(plan: stock.plan, size: .compact)
            }
            .padding(12)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: ([stock.name] + stock.positions).joined(separator: ", ")))
        }
    }

    private func name(_ stock: CellarStock) -> some View {
        Text(stock.name)
            .font(.subheadline.weight(.semibold))
            .tracking(-0.4)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    /// The coordinates on one line, as many as fit, the rest counted.
    private func positions(_ positions: [String], shown: Int) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach((1...max(1, min(shown, positions.count))).reversed(), id: \.self) { count in
                HStack(spacing: 3) {
                    ForEach(positions.prefix(count), id: \.self) { position in
                        HomeWinePosition(position: position, compact: true, dense: true)
                    }
                    if positions.count > count {
                        Text(verbatim: "+\(positions.count - count)")
                            .font(.caption2.weight(.semibold))
                    }
                }
                .fixedSize()
            }
        }
        .foregroundStyle(Color(light: 0x8B2442, dark: 0xD2D0D5))
    }

    private var accessibilityText: String {
        let bottles = String(localized: "\(item.count) bouteilles en cave")
        return [item.title, item.subtitle, bottles].compactMap(\.self).joined(separator: ", ")
    }
}

extension CaveCuveeCard.Item {
    /// A wine of the cave, its stock split by cellar in the household's order.
    init(cuvee: CellarCuvee, cellars: [CellarSummary]) {
        let wine = cuvee.wine
        let byCellar = Dictionary(grouping: cuvee.slots, by: \.cellarId)
        let order = cellars.map(\.id).filter { byCellar[$0] != nil }
            + byCellar.keys.filter { id in !cellars.contains { $0.id == id } }.sorted()
        var stocks: [CellarStock] = []
        var reserves: [String: CaveReserveMap.Reserve] = [:]
        for id in order {
            let slots = byCellar[id] ?? []
            let summary = cellars.first { $0.id == id }
            let stock = CellarStock(
                id: id, name: summary?.displayName ?? String(localized: "Cave"),
                rows: summary?.rows ?? 0, cols: summary?.cols ?? 0,
                slots: slots.map { .init(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel) }
            )
            stocks.append(stock)
            if case .zones = stock.plan, let summary {
                reserves[id] = .init(
                    cellarId: id, name: stock.name, rows: summary.rows, cols: summary.cols,
                    bottles: slots.map { .init(id: $0.beverageId, row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel) }
                )
            }
        }
        let producer = wine.listDomain
        self.init(
            id: cuvee.key,
            wineId: wine.id,
            artwork: HomeWineList.Item(
                id: cuvee.key, wineId: wine.id, beverageType: wine.beverageType, subtype: wine.subtype,
                color: wine.color, producer: wine.domain, name: wine.name, vintage: wine.vintage,
                domain: producer, labelFamily: wine.labelFamily, labelTraits: wine.labelTraits,
                appellation: wine.appellation, classification: wine.classification
            ),
            title: wine.name,
            subtitle: [wine.vintage.map(String.init), producer].compactMap(\.self).joined(separator: " · ").nilIfEmpty,
            count: cuvee.slots.count,
            stocks: stocks,
            reserves: reserves
        )
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

extension CaveCuveeCard.Item {
    static let previews: [CaveCuveeCard.Item] = CellarCuvee.previews.map {
        CaveCuveeCard.Item(cuvee: $0, cellars: CellarSummary.previews)
    }
}

#Preview("Toutes les caves") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 13), GridItem(.flexible())], alignment: .leading, spacing: 13) {
            ForEach(CaveCuveeCard.Item.previews) { CaveCuveeCard(item: $0) }
        }
        .padding(20)
    }
}

#Preview("Petite cave") {
    let item = CaveCuveeCard.Item(cuvee: CellarCuvee.previews[1], cellars: CellarSummary.previews)
    CaveCuveeCard(item: item, singleCellar: true).frame(width: 175).padding()
}
