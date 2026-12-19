import SwiftUI

/// The compact slot on both home rails. Keep the actual cellar coordinate intact
/// for VoiceOver and the rest of the app, and pad only a single-digit column. Filled, it is
/// the recent-activity rail's corner: white on a dark plate, a size smaller, like the exit tag.
struct HomeWinePosition: View {
    let position: String
    var filled = false

    var body: some View {
        let row = position.prefix(while: \.isLetter)
        let column = position.dropFirst(row.count)
        HStack(spacing: 2.5) {
            if !row.isEmpty, !column.isEmpty, column.allSatisfy(\.isNumber) {
                Text(verbatim: String(row)).bold()
                Rectangle().fill(ForegroundStyle().opacity(filled ? 0.5 : 0.38)).frame(width: 1, height: filled ? 9 : 11)
                Text(verbatim: column.count == 1 ? "0" + column : String(column))
            } else {
                Text(verbatim: position)
            }
        }
        .font(.system(size: filled ? 11 : 13, weight: filled ? .semibold : .medium, design: .monospaced))
        .lineLimit(1)
        .padding(.horizontal, 4)
        .frame(minWidth: filled ? 34 : 40, minHeight: 20)
        .foregroundStyle(filled ? AnyShapeStyle(.white) : AnyShapeStyle(.foreground))
        .background {
            if filled { RoundedRectangle(cornerRadius: 4).fill(HomeWineExit.plate) }
        }
        .overlay {
            if !filled {
                RoundedRectangle(cornerRadius: 4).strokeBorder(ForegroundStyle().opacity(0.56), lineWidth: 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Position \(position)"))
    }
}

/// The corner of a bottle that left the cellar, on the recent-activity rail: a filled dark
/// square with a white arrow pointing out. No word, so the corner stays clear of the neck.
struct HomeWineExit: View {
    /// Near black whatever the appearance, so white reads on every card tint.
    static let plate = Color(white: 0.12).opacity(0.78)

    var body: some View {
        Image(systemName: "arrow.up.to.line")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 20, height: 20)
            .background(Self.plate, in: .rect(cornerRadius: 4))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Sortie"))
    }
}

#Preview {
    HStack {
        HomeWinePosition(position: "A4")
        HomeWinePosition(position: "B12")
        HomeWinePosition(position: "C3", filled: true)
        HomeWineExit()
    }
}
