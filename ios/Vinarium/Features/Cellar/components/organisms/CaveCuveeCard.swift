import SwiftUI

/// One wine of the cave as a card in search results: the label close up, as on the
/// home, with a red "× 9" running off its edge, and each cellar holding the wine in
/// a footer underneath with its name, positions and mini-plan. A reserve's line unfolds
/// the card into the reserve's map.
struct CaveCuveeCard: View {
    let item: Item
    var onOpen: (String) -> Void = { _ in }
    var onUnfold: (String) -> Void = { _ in }
    var onTakeOut: () -> Void = {}

    struct Item: Identifiable, Equatable {
        /// The cuvée's key.
        let id: String
        /// The bottle the card opens.
        let wineId: String
        let artwork: HomeWineList.Item
        /// Precomputed bottle style so scrolling cards never recompute it or hit `Calendar.current`.
        let style: BottleArtwork.Style
        let title: String
        let subtitle: String?
        let count: Int
        /// Every bottle's slot in the cellars shown, for grouping into row rails.
        let slots: [CuveeSlot]
        /// Every cellar holding the wine, in the household's order.
        let stocks: [CellarStock]
        /// The bottles of each large reserve, by cellar id, for its unfolded map.
        let reserves: [String: CaveReserveMap.Reserve]
        var isFavorite = false
        /// What the wine's first bottle cost, without cents, formatted once so scrolling
        /// cards never do it; nil when no price was entered.
        var price: String?
    }

    var body: some View {
        VStack(spacing: 0) {
            Button { onOpen(item.wineId) } label: {
                HomeWineCard(
                    item: item.artwork, title: item.title, subtitle: item.subtitle,
                    tag: .count(item.count), titleLines: 1,
                    bottomRadius: item.stocks.isEmpty ? 16 : 0
                )
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(accessibilityText))
            .accessibilityIdentifier("cave-card-\(item.wineId)")
            .contextMenu {
                Button("Sortir de la cave", systemImage: "arrow.up.circle", action: onTakeOut)
            }

            if !item.stocks.isEmpty {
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
                    name(stock)
                    CellarPlan(plan: stock.plan)
                    positions(stock.positions)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: ([stock.name] + stock.positions).joined(separator: ", ")))
            .accessibilityHint(Text("Déplier la réserve"))
            .accessibilityIdentifier("cave-reserve-\(item.wineId)-\(stock.id)")
        case .open:
            HStack(spacing: 8) {
                name(stock)
                if stock.count > 1 { CellarCountTag(count: stock.count) }
                Spacer(minLength: 0)
                CellarPlan(plan: stock.plan, size: .compact)
            }
            .padding(12)
            .accessibilityElement(children: .combine)
        case .dots, .pin:
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    name(stock)
                    positions(stock.positions)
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

    /// The coordinates on one line that scrolls sideways, the chip cut at the edge
    /// fading out so the rest reads as there to scroll to.
    private func positions(_ positions: [String]) -> some View {
        PositionStrip(positions: positions)
            .foregroundStyle(Color(light: 0x8B2442, dark: 0xD2D0D5))
    }

    private var accessibilityText: String {
        let bottles = String(localized: "\(item.count) bouteilles en cave")
        return [item.title, item.subtitle, bottles].compactMap(\.self).joined(separator: ", ")
    }
}

extension CaveCuveeCard.Item {
    /// A wine of the cave, its stock split by cellar in the household's order.
    init(cuvee: CellarCuvee, cellars: [CellarSummary], year: Int = Calendar.current.component(.year, from: .now)) {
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
                bottles: slots
            )
            stocks.append(stock)
            if case .zones = stock.plan, let summary {
                reserves[id] = .init(
                    cellarId: id, name: stock.name, rows: summary.rows, cols: summary.cols,
                    bottles: slots.filter(\.hasSlot).map { .init(id: $0.beverageId, row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel) }
                )
            }
        }
        let producer = wine.listDomain
        let style = BottleArtwork.Style.of(
            id: wine.id, beverageType: wine.beverageType, subtype: wine.subtype, color: wine.color,
            family: wine.labelFamily, traits: wine.labelTraits, vintage: wine.vintage, year: year
        )
        let artwork = HomeWineList.Item(
            id: cuvee.key, wineId: wine.id, beverageType: wine.beverageType, subtype: wine.subtype,
            color: wine.color, producer: wine.domain, name: wine.name, vintage: wine.vintage,
            domain: producer, labelFamily: wine.labelFamily, labelTraits: wine.labelTraits,
            appellation: wine.appellation, classification: wine.classification,
            price: wine.purchasePrice
        )
        self.init(
            id: cuvee.key,
            wineId: wine.id,
            artwork: artwork,
            style: style,
            title: wine.name,
            subtitle: [wine.vintage.map(String.init), producer].compactMap(\.self).joined(separator: " · ").nilIfEmpty,
            count: cuvee.slots.count,
            slots: cuvee.slots,
            stocks: stocks,
            reserves: reserves,
            isFavorite: wine.isFavorite,
            price: artwork.priceTag
        )
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

extension CaveCuveeCard.Item {
    /// The rail the wine goes on in a cellar without slots: a wine's colour, or
    /// "Pétillant" whatever its colour; a spirit's own kind ("Whisky"); else the
    /// drink ("Bière"), as for a wine or a spirit nothing more is known of.
    var kind: String {
        switch artwork.beverageType {
        case .wine:
            artwork.subtype == .sparkling
                ? artwork.beverageType.kindLabel(.sparkling) : artwork.color?.label ?? artwork.beverageType.label
        case .spirit: artwork.beverageType.kindLabel(artwork.subtype)
        case .beer, .sake, .cider, .other: artwork.beverageType.label
        }
    }

    /// Where that rail stands: the wines first, always in the same order, then the other
    /// drinks, which share one rank.
    var kindRank: Int {
        guard artwork.beverageType == .wine else { return 5 }
        if artwork.subtype == .sparkling { return 3 }
        return switch artwork.color {
        case .red: 0
        case .white: 1
        case .rosé: 2
        case nil: 4
        }
    }

    static let cupboard: [CaveCuveeCard.Item] = CellarCuvee.cupboard.map {
        CaveCuveeCard.Item(cuvee: $0, cellars: CellarSummary.withCupboard)
    }

    static let wineCupboard: [CaveCuveeCard.Item] = CellarCuvee.wineCupboard.map {
        CaveCuveeCard.Item(cuvee: $0, cellars: CellarSummary.withCupboard)
    }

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
    CaveCuveeCard(item: item).frame(width: 175).padding()
}

/// A row of coordinates scrolling sideways. While some lie past the trailing edge,
/// the edge fades out over the chip it cuts; once scrolled, the leading edge does too.
private struct PositionStrip: View {
    let positions: [String]

    @State private var fades = Edges()

    private struct Edges: Equatable {
        var leading = false
        var trailing = false
    }

    private static let fade: CGFloat = 28

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 3) {
                ForEach(positions, id: \.self) { position in
                    HomeWinePosition(position: .slot(position), compact: true, dense: true)
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .onScrollGeometryChange(for: Edges.self) { geometry in
            let offset = geometry.contentOffset.x + geometry.contentInsets.leading
            let hidden = geometry.contentSize.width - geometry.containerSize.width - offset
            return Edges(leading: offset > 1, trailing: hidden > 1)
        } action: { _, edges in
            fades = edges
        }
        .mask {
            HStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                    .frame(width: fades.leading ? Self.fade : 0)
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: fades.trailing ? Self.fade : 0)
            }
        }
        .animation(.easeOut(duration: 0.15), value: fades)
    }
}
