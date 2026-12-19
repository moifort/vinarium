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

/// The corner of a bottle taken out of the cellar, drawn as the slot it no longer holds,
/// with an arrow pointing up out of the cellar.
struct HomeWineExit: View {
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "arrow.up")
                .font(.system(size: 10, weight: .semibold))
            Text("Sortie")
        }
        .font(.system(size: 13, weight: .medium))
        .lineLimit(1)
        .padding(.horizontal, 5)
        .frame(minHeight: 20)
        .overlay {
            RoundedRectangle(cornerRadius: 4).strokeBorder(ForegroundStyle().opacity(0.56), lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Sortie"))
    }
}

#Preview {
    HStack {
        HomeWinePosition(position: "A4")
        HomeWinePosition(position: "B12")
        HomeWineExit()
    }
}
