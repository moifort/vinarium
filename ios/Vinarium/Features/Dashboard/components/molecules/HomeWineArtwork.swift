import SwiftUI

/// The compact slot on both home rails. Keep the actual cellar coordinate intact
/// for VoiceOver and the rest of the app, and pad only a single-digit column. Compact, it is
/// the recent-activity rail's corner: a size smaller, so it stays clear of the bottle's neck.
struct HomeWinePosition: View {
    let position: BottlePlace
    var compact = false
    /// Tighter still, for a row of a reserve's runs that must hold three.
    var dense = false

    var body: some View {
        let slot = if case let .slot(text) = position { text } else { "" }
        let row = slot.prefix(while: \.isLetter)
        let column = slot.dropFirst(row.count)
        HStack(spacing: 2.5) {
            // A run of neighbours ("C08–10") reads like a single slot.
            if !row.isEmpty, column.first?.isNumber == true, column.allSatisfy({ $0.isNumber || $0 == "–" }) {
                Text(verbatim: String(row)).bold()
                Rectangle().fill(ForegroundStyle().opacity(0.38)).frame(width: 1, height: compact ? 9 : 11)
                Text(verbatim: column.count == 1 ? "0" + column : String(column))
            } else {
                Text(verbatim: position.text)
            }
        }
        .font(.system(size: compact ? 11 : 13, weight: .medium, design: slot.isEmpty ? .default : .monospaced))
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

/// The corner of a bottle that left the cellar, on the recent-activity rail: an outlined
/// square with an arrow pointing out. No word, so the corner stays clear of the neck.
struct HomeWineExit: View {
    var body: some View {
        Image(systemName: "arrow.up.to.line")
            .font(.system(size: 10, weight: .bold))
            .frame(width: 20, height: 20)
            .overlay {
                RoundedRectangle(cornerRadius: 4).strokeBorder(ForegroundStyle().opacity(0.56), lineWidth: 1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Sortie"))
    }
}

/// The corner of a wine scanned without a bottle placed, on the recent-activity rail: the
/// Scanner button's viewfinder in the exit arrow's outlined square.
struct HomeWineScan: View {
    var body: some View {
        Image(systemName: "viewfinder")
            .font(.system(size: 11, weight: .bold))
            .frame(width: 20, height: 20)
            .overlay {
                RoundedRectangle(cornerRadius: 4).strokeBorder(ForegroundStyle().opacity(0.56), lineWidth: 1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Scanné"))
    }
}

#Preview {
    HStack {
        HomeWinePosition(position: "A4")
        HomeWinePosition(position: "B12")
        HomeWinePosition(position: "C3", compact: true)
        HomeWinePosition(position: .cellar("Placard"), compact: true)
        HomeWineExit()
        HomeWineScan()
    }
}
