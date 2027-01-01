import SwiftUI

/// The drinks a search found, under the reason each was found for.
struct SearchResultList: View {
    let groups: [Group]
    let onWineTapped: (String) -> Void

    var body: some View {
        List {
            ForEach(groups) { group in
                Section {
                    ForEach(group.items) { item in
                        Button {
                            onWineTapped(item.id)
                        } label: {
                            SearchResultRow(
                                beverageType: item.beverageType,
                                color: item.color,
                                domain: item.domain,
                                name: item.name,
                                subtitle: item.subtitle,
                                rating: item.rating,
                                isFavorite: item.isFavorite,
                                isInCellar: item.isInCellar,
                                ownerName: item.ownerName
                            )
                        }
                        .tint(.primary)
                    }
                } header: {
                    Text(group.label)
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

extension SearchResultList {
    struct Group: Identifiable, Equatable {
        let label: String
        let items: [Item]
        var id: String { label }
    }

    struct Item: Identifiable, Equatable {
        let id: String
        var beverageType: BeverageType = .wine
        let color: WineColor?
        var domain: String? = nil
        let name: String
        let subtitle: String?
        let rating: Int?
        let isFavorite: Bool
        var isInCellar: Bool = false
        /// The household member this wine belongs to; nil for the viewer's own.
        var ownerName: String? = nil
    }
}

#Preview {
    SearchResultList(
        groups: [
            .init(label: "2018", items: [
                .init(id: "1", color: .red, name: "Château La Sauvageonne Cuvée Les Oliviers", subtitle: "2018 \u{2022} Bordeaux", rating: 4, isFavorite: true, isInCellar: true),
                .init(id: "3", color: .red, name: "Chauteau Poupchette", subtitle: "2018 \u{2022} Poupchaux", rating: 4, isFavorite: false),
            ]),
            .init(label: "2021", items: [
                .init(id: "2", color: .white, domain: "Didier Dagueneau", name: "Pouilly-Fum\u{00E9}", subtitle: "2021", rating: 5, isFavorite: true),
                .init(id: "4", color: .red, name: "Pauillac Grand Cru", subtitle: "2021 \u{2022} Bordeaux", rating: 4, isFavorite: false, isInCellar: true, ownerName: "Marie"),
            ]),
        ],
        onWineTapped: { _ in }
    )
}
