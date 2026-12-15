import SwiftUI

/// What a wine is, as Shiori's book page sets its "Informations": one grid of tiles
/// two to a row, parted by hairlines and bordered by one, rounded only outside, each a small caption over
/// its value. A long value (the grape varieties) takes a row of its own, and a last
/// odd tile runs across the width, so the grid never ends on a hole. Only the facts
/// given are drawn. A long press copies a value.
struct WineFactList: View {
    let facts: [Fact]

    struct Fact: Identifiable {
        /// Already localised: the screen words it, the producer's title by beverage.
        let title: String
        let value: String
        var isWide = false
        let id: String
    }

    private static let cornerRadius: CGFloat = 14

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        // Square tiles side by side on one ground, hairlines drawn between them: only
        // the grid's outer corners are rounded.
        let hairline = 1 / displayScale
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: 0) {
                    ForEach(Array(row.enumerated()), id: \.element.id) { column, fact in
                        tile(fact)
                            .overlay(alignment: .leading) {
                                if column > 0 {
                                    Rectangle().fill(Color(.separator)).frame(width: hairline)
                                }
                            }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .overlay(alignment: .top) {
                    if index > 0 {
                        Rectangle().fill(Color(.separator)).frame(height: hairline)
                    }
                }
            }
        }
        .background(Color(.secondarySystemBackground))
        .clipShape(.rect(cornerRadius: Self.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .strokeBorder(Color(.separator), lineWidth: hairline)
        }
    }

    /// The facts two at a time, a wide one alone on its row.
    private var rows: [[Fact]] {
        var rows: [[Fact]] = []
        var current: [Fact] = []
        for fact in facts {
            if fact.isWide {
                if !current.isEmpty { rows.append(current); current = [] }
                rows.append([fact])
            } else {
                current.append(fact)
                if current.count == 2 { rows.append(current); current = [] }
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }

    private func tile(_ fact: Fact) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: fact.title)
                .font(.footnote)
                .textCase(.uppercase)
                .tracking(0.3)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(verbatim: fact.value)
                .font(.body.weight(.semibold))
                .lineLimit(fact.isWide ? 3 : 2)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(.rect)
        .contextMenu {
            Button("Copier", systemImage: "doc.on.doc") {
                UIPasteboard.general.string = fact.value
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wine-fact-\(fact.id)")
    }
}

#Preview {
    WineFactList(facts: [
        .init(title: "Domaine", value: "Château Margaux", id: "producer"),
        .init(title: "Cuvée", value: "Pavillon Rouge", id: "cuvee"),
        .init(title: "Millésime", value: "2015", id: "vintage"),
        .init(title: "Alcool", value: "13,5 % vol", id: "alcohol"),
        .init(title: "Appellation", value: "Margaux", id: "appellation"),
        .init(title: "Cépages", value: "Cabernet Sauvignon, Merlot", isWide: true, id: "grapes"),
        .init(title: "Pays", value: "France", id: "country"),
    ])
    .padding(24)
}
