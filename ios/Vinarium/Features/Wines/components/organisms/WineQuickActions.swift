import SwiftUI

/// Filled cards travel with the location above history. The same fields, when
/// empty, are independent shortcuts alongside the file picker below comments.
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
        case .attachment: []
        }
    }

    private var shortcuts: [Tile] {
        var result: [Tile] = []
        for tile in [Tile.company, .giver, .recommendation] where contacts(for: tile).isEmpty {
            if tile == .company || content.canEdit { result.append(tile) }
        }
        if content.canAttach && (content.attachments.count < 5 || content.isUploadingAttachment) {
            result.append(.attachment)
        }
        return result
    }

    private var stacked: Bool { dynamicTypeSize.isAccessibilitySize }
    private var showMap: Bool { content.canEdit || content.hasLocation }

    @ViewBuilder var body: some View {
        switch placement {
        case .summary:
            let people = people
            if content.slot != nil || showMap || !people.isEmpty {
                // A lone person shares the map's row once the bottle has left
                // the cellar. While in stock the slot keeps its place beside it.
                let paired = !stacked && content.slot == nil && showMap && people.count == 1
                VStack(spacing: 8) {
                    if content.slot != nil || showMap {
                        let layout = stacked
                            ? AnyLayout(VStackLayout(spacing: 10))
                            : AnyLayout(HStackLayout(spacing: paired ? 8 : 10))
                        layout {
                            if let slot = content.slot {
                                CellarStockTile(
                                    stocks: slot.stocks, status: slot.status,
                                    onMove: { onAction(.move) }
                                )
                                // Its list of cellars rises over the tiles around it.
                                .zIndex(1)
                            }
                            if showMap {
                                WineLocationMap(
                                    placeName: content.placeName,
                                    latitude: content.latitude, longitude: content.longitude,
                                    fullWidth: stacked || (content.slot == nil && !paired),
                                    canEdit: content.canEdit,
                                    onTap: { onAction(content.latitude != nil && content.longitude != nil ? .showLocation : .editLocation) }
                                )
                            }
                            if paired, let person = people.first {
                                button(person, compact: false)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    // The price comes under the cellar and the place: short beside a
                    // lone person, otherwise alone on its row.
                    if let trend = content.priceTrend, !stacked, let person = people.first, people.count == 1 {
                        HStack(spacing: 8) {
                            price(trend, .short)
                            button(person, compact: false)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        if let trend = content.priceTrend { price(trend, .long) }
                        if !paired && !people.isEmpty { row(people) }
                    }
                }
                .padding(.horizontal, -4)
                .padding(.top, 19)
            }
        case .shortcuts:
            let shortcuts = shortcuts
            if !shortcuts.isEmpty {
                Group {
                    if shortcuts.count == 4 {
                        VStack(spacing: 8) {
                            row(Array(shortcuts.prefix(2)))
                            row(Array(shortcuts.suffix(2)))
                        }
                    } else {
                        row(shortcuts)
                    }
                }
                .padding(.top, 28)
            }
        }
    }

    private func price(_ trend: PriceTrend, _ width: PriceTrendCard.Width) -> some View {
        PriceTrendCard(trend: trend, width: width) { onAction(.showPrice) }
    }

    private func row(_ tiles: [Tile]) -> some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            ForEach(tiles) { tile in
                button(tile, compact: !stacked && tiles.count == 3)
            }
            if !stacked && tiles.count == 1 && placement == .shortcuts {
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
        case .attachment: .addAttachment
        }
    }
}

#Preview {
    WineQuickActions(content: .preview, onAction: { _ in }).padding()
}
