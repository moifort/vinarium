import SwiftUI

/// A slot or cellar name shared by the home journal and the cellar.
struct HomeWinePosition: View {
    let position: BottlePlace
    var compact = false
    /// Tighter still, for a row of a reserve's runs that must hold three.
    var dense = false

    var body: some View {
        switch position {
        case let .cellar(name): CellarTag(name: name)
        case let .slot(slot): slotBadge(slot)
        }
    }

    private func slotBadge(_ slot: String) -> some View {
        let row = slot.prefix(while: \.isLetter)
        let column = slot.dropFirst(row.count)
        return HStack(spacing: 2.5) {
            // A run of neighbours ("C08–10") reads like a single slot.
            if !row.isEmpty, column.first?.isNumber == true, column.allSatisfy({ $0.isNumber || $0 == "–" }) {
                Text(verbatim: String(row)).bold()
                Rectangle().fill(ForegroundStyle().opacity(0.38)).frame(width: 1, height: compact ? 9 : 11)
                Text(verbatim: column.count == 1 ? "0" + column : String(column))
            } else {
                Text(verbatim: position.text)
            }
        }
        .font(.system(size: compact ? 11 : 13, weight: .medium, design: .monospaced))
        .lineLimit(1)
        .padding(.horizontal, dense ? 3 : 4)
        .frame(minWidth: dense ? nil : compact ? 34 : 40, minHeight: 20)
        .overlay {
            RoundedRectangle(cornerRadius: 4).strokeBorder(ForegroundStyle().opacity(0.56), lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: position.spoken))
    }
}

#Preview {
    HStack {
        HomeWinePosition(position: "A4")
        HomeWinePosition(position: "B12")
        HomeWinePosition(position: "C3", compact: true)
        HomeWinePosition(position: .cellar("Placard"), compact: true)
    }
}
