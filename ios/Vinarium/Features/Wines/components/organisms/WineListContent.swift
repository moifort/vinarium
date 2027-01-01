import SwiftUI

/// The drinks, in groups that follow the order asked.
struct WineListContent: View {
    let groups: [Group]
    var hasMore = false
    let onAction: (Action) -> Void

    enum Action {
        case open(String)
        /// A row came on screen.
        case reached(String)
        case loadMore
    }

    private static let radius: CGFloat = 20

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(groups) { group in
                    WineListHeader(header: group.header)
                        .padding(.top, group.id == groups.first?.id ? 8 : 22)
                        .padding(.bottom, 8)
                    ForEach(group.rows) { row($0) }
                }
                if hasMore {
                    LoadMoreRow(loadingLabel: "Chargement de plus de vins") { onAction(.loadMore) }
                        .padding(.vertical, 20)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .accessibilityIdentifier("winelist-rows")
    }

    private func row(_ row: Row) -> some View {
        Button { onAction(.open(row.item.id)) } label: { WineListRow(item: row.item) }
            .buttonStyle(.plain)
            .overlay(alignment: .bottomTrailing) {
                if !row.isLast { Divider().padding(.leading, WineListRow.textLeading) }
            }
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: row.isFirst ? Self.radius : 0, bottomLeadingRadius: row.isLast ? Self.radius : 0,
                bottomTrailingRadius: row.isLast ? Self.radius : 0, topTrailingRadius: row.isFirst ? Self.radius : 0,
                style: .continuous
            ))
            .onAppear { onAction(.reached(row.item.id)) }
    }
}

private struct WineListHeader: View {
    let header: WineSort.Header

    var body: some View {
        SwiftUI.Group {
            switch header {
            case let .title(title):
                Text(verbatim: title)
                    .font(.system(size: 20, weight: .bold))
                    .tracking(-0.45)
            case let .stars(stars):
                HStack(spacing: 2) {
                    ForEach(0..<max(stars, 0), id: \.self) { _ in Image(systemName: "star.fill") }
                }
                .font(.system(size: 15))
                .foregroundStyle(.yellow)
                .frame(minHeight: 25)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Note : \(stars) sur \(5)"))
            }
        }
        .accessibilityAddTraits(.isHeader)
    }
}

extension WineListContent {
    struct Group: Identifiable, Equatable {
        let header: WineSort.Header
        let items: [Item]
        var id: WineSort.Header { header }

        /// The group and the place in it are part of the row's identity: a lazy stack reuses
        /// as it was a row that moved to another group, old corners and old stars included.
        var rows: [Row] {
            items.enumerated().map { Row(header: header, item: $1, isFirst: $0 == 0, isLast: $0 == items.count - 1) }
        }
    }

    struct Row: Identifiable, Equatable {
        let header: WineSort.Header
        let item: Item
        let isFirst: Bool
        let isLast: Bool
        var id: [AnyHashable] { [header, item.id, isFirst, isLast] }
    }

    struct Item: Identifiable, Equatable {
        let bottle: WinesShowcase.Bottle
        var isFavorite = false
        var note: Note?
        var place: BottlePlace?
        var id: String { bottle.id }
    }

    /// The one thing worth knowing about a drink, the first that applies.
    enum Note: Hashable {
        /// The household member it belongs to.
        case owner(String)
        case stars(Int)
        case advice(String)
        /// Tasted, without stars yet.
        case toRate
        case drinkBefore(Int)
    }

    nonisolated static func groups(of wines: [Wine], sort: WineSort) -> [Group] {
        sort.groups(of: wines).map { Group(header: $0.header, items: $0.wines.map(Item.init)) }
    }
}

extension WineListContent.Item {
    init(_ wine: Wine) {
        bottle = .init(wine)
        isFavorite = wine.isFavorite
        note = if let owner = wine.ownerName {
            .owner(owner)
        } else if let rating = wine.rating {
            .stars(rating)
        } else if wine.consumedDate != nil {
            .toRate
        } else if wine.isRecommended, let person = wine.recommendedBy, !person.isEmpty {
            .advice(person)
        } else if wine.isInCellar, let year = wine.drinkUntil {
            .drinkBefore(year)
        } else {
            nil
        }
        place = if let row = wine.cellarRowLabel, let column = wine.cellarColLabel, wine.cellarHasSlot != false {
            .slot("\(row)\(column)")
        } else if wine.isInCellar {
            .cellar("")
        } else {
            nil
        }
    }
}

#Preview("Rows") {
    WineListContent(groups: WineListContent.Group.previews, hasMore: true) { _ in }
}
