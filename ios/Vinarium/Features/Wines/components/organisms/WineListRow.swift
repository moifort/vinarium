import SwiftUI

/// A drink of the list: its label, what names it, and the one thing worth knowing about it.
struct WineListRow: View {
    let item: WineListContent.Item

    static let height: CGFloat = 88
    static let textLeading: CGFloat = 94

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 5) {
                    Text(verbatim: item.bottle.name)
                        .font(.system(size: 16, weight: .semibold))
                        .tracking(-0.4)
                        .lineLimit(1)
                    if item.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.red)
                            .accessibilityLabel(Text("Favori"))
                    }
                }
                if let subtitle = item.bottle.subtitle {
                    Text(verbatim: subtitle)
                        .font(.system(size: 14))
                        .tracking(-0.2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                note
                    .frame(height: 20)
                    .padding(.top, 3)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                if let price = HomeWineList.Item.priceTag(item.bottle.price) { PriceTag(content: .price(price)) }
                Spacer(minLength: 0)
                place.padding(.trailing, 12)
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.top, 12)
            .padding(.bottom, 13)
        }
        .padding(.leading, Self.textLeading)
        .frame(height: Self.height)
        .background(alignment: .leading) {
            BottleThumbnail(bottle: item.bottle, size: CGSize(width: 78, height: Self.height), height: 186)
        }
        .background(Color(.secondarySystemBackground))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var note: some View {
        switch item.note {
        case let .owner(name): MemberTag(name: name)
        case let .stars(rating):
            HStack(spacing: 1) {
                ForEach(0..<max(rating, 0), id: \.self) { _ in Image(systemName: "star.fill") }
            }
            .font(.system(size: 11))
            .foregroundStyle(.yellow)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Note : \(rating) sur \(5)"))
        case let .advice(person):
            Label("Conseillé par \(person)", systemImage: "bookmark.fill")
                .labelStyle(NoteLabelStyle())
        case .toRate:
            Text("À noter")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.wineInk)
        case let .drinkBefore(year):
            Text("À boire avant \(String(year))")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        case nil: EmptyView()
        }
    }

    @ViewBuilder
    private var place: some View {
        switch item.place {
        case let .slot(slot): HomeWinePosition(position: .slot(slot), compact: true)
        case .cellar:
            Image(systemName: "cabinet")
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text("En cave"))
        case nil: EmptyView()
        }
    }
}

private struct NoteLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.system(size: 10))
            configuration.title.font(.system(size: 13)).lineLimit(1)
        }
        .foregroundStyle(.secondary)
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 1) {
            ForEach(WineListContent.Group.previews.flatMap(\.items)) { WineListRow(item: $0) }
        }
        .clipShape(.rect(cornerRadius: 20))
        .padding(20)
    }
}
