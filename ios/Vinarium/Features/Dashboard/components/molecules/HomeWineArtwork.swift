import SwiftUI

/// The compact slot on both home rails. Keep the actual cellar coordinate intact
/// for VoiceOver and the rest of the app, and pad only a single-digit column.
struct HomeWinePosition: View {
    let position: String

    var body: some View {
        let row = position.prefix(while: \.isLetter)
        let column = position.dropFirst(row.count)
        HStack(spacing: 2.5) {
            if !row.isEmpty, !column.isEmpty, column.allSatisfy(\.isNumber) {
                Text(verbatim: String(row)).bold()
                Rectangle().fill(ForegroundStyle().opacity(0.38)).frame(width: 1, height: 11)
                Text(verbatim: column.count == 1 ? "0" + column : String(column))
            } else {
                Text(verbatim: position)
            }
        }
        .font(.system(size: 13, weight: .medium, design: .monospaced))
        .lineLimit(1)
        .padding(.horizontal, 4)
        .frame(minWidth: 40, minHeight: 20)
        .overlay {
            RoundedRectangle(cornerRadius: 4).strokeBorder(ForegroundStyle().opacity(0.56), lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Position \(position)"))
    }
}

/// The corner of a bottle on the recent-activity rail: a filled dark square with one white arrow,
/// pointing into the cellar for a bottle that came in, out of it for one that left. No word,
/// so the corner stays clear of the bottle's neck.
struct HomeWineMovement: View {
    enum Direction { case entry, exit }
    let direction: Direction

    var body: some View {
        Image(systemName: direction == .entry ? "arrow.down.to.line" : "arrow.up.to.line")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 20, height: 20)
            // Filled near black whatever the appearance, so the white arrow reads on every card tint.
            .background(Color(white: 0.12).opacity(0.78), in: .rect(cornerRadius: 4))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(direction == .entry ? Text("Entrée") : Text("Sortie"))
    }
}

#Preview {
    HStack {
        HomeWinePosition(position: "A4")
        HomeWinePosition(position: "B12")
        HomeWineMovement(direction: .entry)
        HomeWineMovement(direction: .exit)
    }
}
