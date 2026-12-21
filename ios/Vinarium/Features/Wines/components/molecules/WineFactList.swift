import SwiftUI

/// What a wine is, as one grid of tiles with a divider between columns and a rounded edge,
/// each a small caption over its value. Short figures (vintage, alcohol, price) share a
/// three-column top band, the rest pair up two to a row, and long lists (grapes) take a
/// row of their own. When a run of paired tiles is odd, its first tile spans the row so
/// trailing pairs (such as region and country, or purchase and cellar dates) stay together.
/// Only the facts given are drawn. A long press copies a value.
/// On a page where they can be corrected, each tile is a button and a fact still unknown
/// keeps its tile, asking to be filled in.
struct WineFactList: View {
    let facts: [Fact]
    /// Opens a fact to correct it; nil where the grid is only read.
    var onEdit: ((Fact) -> Void)?
    /// The grid's last row, unfolding the facts left out.
    var disclosure: Disclosure?

    struct Disclosure {
        let isExpanded: Bool
        let toggle: () -> Void
    }

    struct Fact: Identifiable {
        /// Already localised: the screen words it, the producer's title by beverage.
        let title: String
        /// Nil for a fact still unknown.
        let value: String?
        var size: Size = .half
        /// Forces a new row before this tile so unrelated themes never pair up.
        var startsRow = false
        let id: String
    }

    enum Size {
        /// A short figure: up to three side by side in one row.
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
            if let disclosure {
                Button(action: disclosure.toggle) {
                    HStack(spacing: 6) {
                        Text(disclosure.isExpanded ? "Voir moins" : "Voir tous les détails")
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .rotationEffect(.degrees(disclosure.isExpanded ? 180 : 0))
                            .accessibilityHidden(true)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Color.wineInk)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wine-facts-disclosure")
                .overlay(alignment: .top) {
                    Rectangle().fill(Color(.separator)).frame(height: hairline)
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

    /// Compact figures up to three across, wide values alone, and paired tiles two at a time.
    private var rows: [[Fact]] {
        var rows: [[Fact]] = []
        var compact: [Fact] = []
        var half: [Fact] = []

        func flushCompact() {
            guard !compact.isEmpty else { return }
            rows.append(compact)
            compact = []
        }

        func flushHalf() {
            guard !half.isEmpty else { return }
            var index = 0
            // An odd run gives the full row to its first tile (producer, owner) instead of
            // leaving a short trailing fact (country, date) alone at the foot of the block.
            if half.count % 2 == 1 {
                rows.append([half[0]])
                index = 1
            }
            while index < half.count {
                rows.append(Array(half[index..<min(index + 2, half.count)]))
                index += 2
            }
            half = []
        }

        for fact in facts {
            if fact.startsRow {
                flushCompact()
                flushHalf()
            }
            switch fact.size {
            case .compact:
                flushHalf()
                compact.append(fact)
                if compact.count == 3 { flushCompact() }
            case .half:
                if compact.count == 1 {
                    half.append(compact.removeFirst())
                } else {
                    flushCompact()
                }
                half.append(fact)
            case .wide:
                flushCompact()
                flushHalf()
                rows.append([fact])
            }
        }
        flushCompact()
        flushHalf()
        return rows
    }

    @ViewBuilder private func tile(_ fact: Fact) -> some View {
        Group {
            if let onEdit {
                Button { onEdit(fact) } label: { words(fact) }
                    .buttonStyle(.plain)
            } else {
                words(fact)
            }
        }
        .contextMenu {
            if let value = fact.value {
                Button("Copier", systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = value
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wine-fact-\(fact.id)")
    }

    private func words(_ fact: Fact) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: fact.title)
                .font(.footnote)
                .textCase(.uppercase)
                .tracking(0.3)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            if let value = fact.value {
                Text(verbatim: value)
                    .font(.body.weight(.semibold))
                    .multilineTextAlignment(.leading)
            } else {
                Text("Ajouter")
                    .foregroundStyle(Color.wineInk)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(.rect)
    }
}

#Preview("Few facts") {
    WineFactList(facts: [
        .init(title: "Millésime", value: "2021", size: .compact, id: "vintage"),
        .init(title: "Prix", value: "18 €", size: .compact, id: "price"),
        .init(title: "Domaine", value: "Weingut Dr. Loosen", id: "producer"),
        .init(title: "Appellation", value: "Mosel", id: "appellation"),
        .init(title: "Région", value: "Mosel", id: "region"),
        .init(title: "Pays", value: "Allemagne", id: "country"),
        .init(title: "Date d'achat", value: "26 févr. 2026", startsRow: true, id: "purchaseDate"),
    ])
    .padding(24)
}

#Preview {
    WineFactList(facts: [
        .init(title: "Millésime", value: "2015", size: .compact, id: "vintage"),
        .init(title: "Alcool", value: "13,5 %", size: .compact, id: "alcohol"),
        .init(title: "Prix", value: "250 €", size: .compact, id: "price"),
        .init(title: "Domaine", value: "Château Margaux", id: "producer"),
        .init(title: "Cuvée", value: "Pavillon Rouge", id: "cuvee"),
        .init(title: "Appellation", value: "Margaux", id: "appellation"),
        .init(title: "Classification", value: "Premier Grand Cru Classé", id: "classification"),
        .init(title: "Région", value: "Bordeaux", id: "region"),
        .init(title: "Pays", value: "France", id: "country"),
        .init(title: "Cépages", value: "Cabernet Sauvignon, Merlot", size: .wide, id: "grapes"),
        .init(title: "Date d'achat", value: "12 sept. 2026", startsRow: true, id: "purchaseDate"),
        .init(title: "Entrée le", value: "4 oct. 2026", id: "dateIn"),
    ])
    .padding(24)
}

#Preview("To correct") {
    WineFactList(
        facts: [
            .init(title: "Millésime", value: "2016", size: .compact, id: "vintage"),
            .init(title: "Alcool", value: nil, size: .compact, id: "alcohol"),
            .init(title: "Prix", value: "180 €", size: .compact, id: "price"),
        ],
        onEdit: { _ in },
        disclosure: .init(isExpanded: false, toggle: {})
    )
    .padding(24)
}
