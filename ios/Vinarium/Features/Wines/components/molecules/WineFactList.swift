import SwiftUI

/// What a wine is, as one grid of tiles with a divider between columns and a rounded edge,
/// each a small caption over its value. A tile is sized by what it holds: short figures
/// (vintage, alcohol, price, country) share one compact band, long names (appellation,
/// producer, grapes) take a row of their own and wrap instead of truncating, the rest go two
/// to a row and a last odd one runs across the width, so the grid never ends on a hole.
/// Only the facts given are drawn. A long press copies a value.
struct WineFactList: View {
    let facts: [Fact]

    struct Fact: Identifiable {
        /// Already localised: the screen words it, the producer's title by beverage.
        let title: String
        let value: String
        var size: Size = .half
        let id: String
    }

    enum Size {
        /// A short figure, up to four side by side in one band.
        case compact
        /// Two to a row.
        case half
        /// A row of its own.
        case wide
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
                        tile(fact, isLone: row.count == 1)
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

    /// The compact facts in bands of four, each wide one alone, the halves two at a time.
    /// The size a fact is drawn at. Two compact facts or fewer make no band: they are drawn as
    /// halves, so they line up with the pairs below instead of standing centred on their own.
    private func size(of fact: Fact) -> Size {
        guard fact.size == .compact else { return fact.size }
        return facts.count(where: { $0.size == .compact }) > 2 ? .compact : .half
    }

    private var rows: [[Fact]] {
        var rows: [[Fact]] = []
        var compact: [Fact] = []
        var half: [Fact] = []
        for fact in facts {
            switch size(of: fact) {
            case .compact:
                if !half.isEmpty { rows.append(half); half = [] }
                compact.append(fact)
                if compact.count == 4 { rows.append(compact); compact = [] }
            case .half:
                if !compact.isEmpty { rows.append(compact); compact = [] }
                half.append(fact)
                if half.count == 2 { rows.append(half); half = [] }
            case .wide:
                if !compact.isEmpty { rows.append(compact); compact = [] }
                if !half.isEmpty { rows.append(half); half = [] }
                rows.append([fact])
            }
        }
        if !compact.isEmpty { rows.append(compact) }
        if !half.isEmpty { rows.append(half) }
        return rows
    }

    @ViewBuilder
    private func tile(_ fact: Fact, isLone: Bool) -> some View {
        Group {
            if size(of: fact) == .compact {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: fact.title)
                        .font(.caption2)
                        .textCase(.uppercase)
                        .tracking(0.3)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(verbatim: fact.value)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: fact.title)
                        .font(.footnote)
                        .textCase(.uppercase)
                        .tracking(0.3)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(verbatim: fact.value)
                        .font(.body.weight(.semibold))
                        .lineLimit(isLone ? nil : 2)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
        }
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

#Preview("Two short facts") {
    WineFactList(facts: [
        .init(title: "Prix", value: "4 €", size: .compact, id: "price"),
        .init(title: "Pays", value: "Portugal", size: .compact, id: "country"),
        .init(title: "Appellation", value: "Alentejo", size: .wide, id: "appellation"),
        .init(title: "Région", value: "Alentejo", id: "region"),
        .init(title: "Date d'achat", value: "26 févr. 2026", id: "purchaseDate"),
    ])
    .padding(24)
}

#Preview {
    WineFactList(facts: [
        .init(title: "Millésime", value: "2015", size: .compact, id: "vintage"),
        .init(title: "Alcool", value: "13,5 %", size: .compact, id: "alcohol"),
        .init(title: "Prix", value: "250 €", size: .compact, id: "price"),
        .init(title: "Pays", value: "Nouvelle-Zélande", size: .compact, id: "country"),
        .init(title: "Appellation", value: "Margaux", size: .wide, id: "appellation"),
        .init(title: "Domaine", value: "Château Margaux", size: .wide, id: "producer"),
        .init(title: "Cuvée", value: "Pavillon Rouge", size: .wide, id: "cuvee"),
        .init(title: "Cépages", value: "Cabernet Sauvignon, Merlot", size: .wide, id: "grapes"),
        .init(title: "Région", value: "Bordeaux", id: "region"),
        .init(title: "Date d'achat", value: "12 sept. 2026", id: "purchaseDate"),
        .init(title: "Entrée le", value: "4 oct. 2026", id: "dateIn"),
    ])
    .padding(24)
}
