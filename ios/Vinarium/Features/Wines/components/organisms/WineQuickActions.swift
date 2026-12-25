import SwiftUI

/// What is known of the bottle, above its history: its cellar, its price, its tasting
/// place, the people around it. What is still empty is a shortcut below the comments,
/// alongside the file picker.
struct WineQuickActions: View {
    enum Placement { case summary, shortcuts }
    var placement: Placement = .shortcuts
    let content: WineDetailPage.Content
    var onAction: (WineDetailPage.Action) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private typealias Tile = WineActionTile.Kind

    private var people: [Tile] {
        [.company, .giver, .recommendation].filter { !contacts(for: $0).isEmpty }
    }

    private func contacts(for tile: Tile) -> [TastingCompanion] {
        switch tile {
        case .company: content.people(for: .company)
        case .giver: content.people(for: .giver)
        case .recommendation: content.recommendation?.person.map { [$0] } ?? []
        case .place, .attachment: []
        }
    }

    private var shortcuts: [Tile] {
        var result: [Tile] = []
        for tile in [Tile.company, .giver, .recommendation] where contacts(for: tile).isEmpty {
            if tile == .company || content.canEdit { result.append(tile) }
        }
        if content.canEdit && !content.hasLocation { result.append(.place) }
        if content.canAttach && (content.attachments.count < 5 || content.isUploadingAttachment) {
            result.append(.attachment)
        }
        return result
    }

    private var stacked: Bool { dynamicTypeSize.isAccessibilitySize }

    private enum Card: Hashable { case cellar, price, place, person(Tile) }

    /// The cellar, the price, the place and a lone person go two to a row, the last one
    /// alone across its own. Several people share the row after them.
    private var cards: [[Card]] {
        var known: [Card] = []
        if content.slot != nil { known.append(.cellar) }
        if content.priceTrend != nil { known.append(.price) }
        if content.hasLocation { known.append(.place) }
        let people = people.map(Card.person)
        if people.count == 1 { known += people }
        let rows = stride(from: 0, to: known.count, by: 2).map { Array(known[$0..<min($0 + 2, known.count)]) }
        return people.count > 1 ? rows + [people] : rows
    }

    @ViewBuilder var body: some View {
        switch placement {
        case .summary:
            let cards = cards
            if !cards.isEmpty {
                VStack(spacing: 8) {
                    // Named after its first card, so the cellar keeps the one it shows when
                    // another card joins it.
                    ForEach(cards, id: \.[0]) { row in
                        let layout = stacked
                            ? AnyLayout(VStackLayout(spacing: 8))
                            : AnyLayout(HStackLayout(spacing: 8))
                        layout {
                            ForEach(row, id: \.self) { card in
                                self.card(card, among: row.count)
                                    .frame(minHeight: 112)
                                    .zIndex(card == .cellar ? 1 : 0)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        // Its list of cellars rises over the cards around it.
                        .zIndex(row.contains(.cellar) ? 1 : 0)
                    }
                }
                .padding(.horizontal, -4)
                .padding(.top, 19)
            }
        case .shortcuts:
            let shortcuts = shortcuts
            if !shortcuts.isEmpty {
                // Four go two by two, five as three then two.
                let first = shortcuts.count > 3 ? (shortcuts.count + 1) / 2 : shortcuts.count
                VStack(spacing: 8) {
                    row(Array(shortcuts.prefix(first)))
                    if first < shortcuts.count { row(Array(shortcuts.dropFirst(first))) }
                }
                .padding(.top, 28)
            }
        }
    }

    @ViewBuilder private func card(_ card: Card, among count: Int) -> some View {
        switch card {
        case .cellar:
            if let slot = content.slot {
                CellarStockTile(stocks: slot.stocks, status: slot.status, onMove: { onAction(.move) })
            }
        case .price:
            if let trend = content.priceTrend {
                PriceTrendCard(trend: trend) { onAction(.showPrice) }
            }
        case .place:
            WineLocationMap(
                placeName: content.placeName,
                latitude: content.latitude, longitude: content.longitude,
                fullWidth: stacked || count == 1,
                canEdit: content.canEdit,
                onTap: { onAction(content.latitude != nil && content.longitude != nil ? .showLocation : .editLocation) }
            )
        case let .person(tile):
            button(tile, compact: !stacked && count == 3)
        }
    }

    private func row(_ tiles: [Tile]) -> some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            ForEach(tiles) { tile in
                button(tile, compact: !stacked && tiles.count == 3)
            }
            if !stacked && tiles.count == 1 {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func button(_ tile: Tile, compact: Bool) -> some View {
        let contacts = contacts(for: tile)
        let uploading = tile == .attachment && content.isUploadingAttachment
        let readOnly = !contacts.isEmpty && tile != .company && !content.canEdit
        return WineActionTile(kind: tile, people: contacts, compact: compact, isWorking: uploading) {
            onAction(action(of: tile))
        }
        .disabled(uploading || readOnly)
    }

    private func action(of tile: Tile) -> WineDetailPage.Action {
        switch tile {
        case .giver: .addPeople(.giver)
        case .recommendation: .editRecommendation
        case .company: .addPeople(.company)
        case .place: .editLocation
        case .attachment: .addAttachment
        }
    }
}

#Preview {
    WineQuickActions(content: .preview, onAction: { _ in }).padding()
}
