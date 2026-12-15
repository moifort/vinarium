import SwiftUI

/// What a wine is, one fact per row: the name of the fact on the left in grey, its
/// value on the right in medium weight, hairlines between the rows. A long value
/// (the grape varieties) wraps under itself, still right-aligned. Only the facts given
/// are drawn. A long press copies a value.
struct WineFactList: View {
    let facts: [Fact]

    struct Fact: Identifiable {
        /// Already localised: the screen words it, the producer's title by beverage.
        let title: String
        let value: String
        var isWide = false
        let id: String
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(facts.enumerated()), id: \.element.id) { index, fact in
                row(fact, below: index > 0)
            }
        }
    }

    private func row(_ fact: Fact, below: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(verbatim: fact.title)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(verbatim: fact.value)
                .fontWeight(.medium)
                .multilineTextAlignment(.trailing)
                .lineLimit(fact.isWide ? 3 : 1)
                .minimumScaleFactor(0.85)
        }
        .font(.system(size: 16))
        .padding(.vertical, 12)
        .overlay(alignment: .top) {
            if below { Rectangle().fill(Color(.separator)).frame(height: 1 / 3) }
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
