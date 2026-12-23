import SwiftUI

/// One slot as a line of the move sheets. A free slot is drawn exactly as a filled one:
/// same height, same tag, "Place libre" where the wine's name stands.
struct SlotChoiceRow: View {
    /// Nil when the row has no place to tell: a bottle among those of a cellar without slots.
    let label: BottlePlace?
    let title: String
    let subtitle: String
    /// The search names this slot: its tag takes the accent colour.
    var isNamed = false
    /// Bottles this line stands for, drawn from two up.
    var count = 1
    var trailing: Trailing = .none

    enum Trailing {
        /// The slot the bottle leaves.
        case here
        /// The bottle goes there.
        case move
        /// The bottle trades places with the one standing there.
        case swap
        /// The line leads to the next step.
        case open
        case none
    }

    var body: some View {
        HStack(spacing: 12) {
            if let label { tag(label) }
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: title)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(verbatim: subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if count > 1 { CellarCountTag(count: count) }
            trailingMark
        }
        .frame(minHeight: 48)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func tag(_ label: BottlePlace) -> some View {
        let isSlot = if case .slot = label { true } else { false }
        return Text(verbatim: label.text)
            .font(isSlot ? .subheadline.monospaced() : .subheadline)
            .lineLimit(1)
            .foregroundStyle(isNamed ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(isNamed ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary), lineWidth: 1)
            }
    }

    @ViewBuilder
    private var trailingMark: some View {
        switch trailing {
        case .here:
            Text("Ici")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color(.tertiarySystemFill), in: .capsule)
        case .move: mark("arrow.right", "Déplacer")
        case .swap: mark("arrow.left.arrow.right", "Échanger")
        case .open:
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        case .none: EmptyView()
        }
    }

    private func mark(_ symbol: String, _ meaning: LocalizedStringKey) -> some View {
        Image(systemName: symbol)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(minWidth: 22)
            .accessibilityLabel(Text(meaning))
    }
}

#Preview {
    List {
        SlotChoiceRow(label: "A01", title: "Pavillon Rouge", subtitle: "2015 · Château Margaux", trailing: .here)
        SlotChoiceRow(label: "A02", title: "Place libre", subtitle: "Cave du bas", isNamed: true, trailing: .move)
        SlotChoiceRow(label: "A03", title: "Les Charmes", subtitle: "2020 · Domaine Roulot", trailing: .swap)
        SlotChoiceRow(label: "B01", title: "Bandol Rosé", subtitle: "2023 · Domaine Tempier", trailing: .open)
        SlotChoiceRow(label: nil, title: "Cuvée de l’Océan", subtitle: "Trois Rivières", count: 3, trailing: .open)
    }
}
