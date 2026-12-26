import SwiftUI

/// The one way into a cellar without slots, drawn as the free slots are: nothing to choose,
/// the bottle goes in.
struct OpenCellarCard: View {
    let cellarName: String
    let onTap: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Text("Ranger dans \(cellarName)")
                    .fontWeight(.semibold)
                    .lineLimit(2)
                Spacer(minLength: 0)
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 30, height: 30)
                    .background(
                        colorScheme == .dark ? Color(hex: 0xE1FAFF).opacity(0.17) : .white.opacity(0.66), in: .circle
                    )
                    .accessibilityHidden(true)
            }
            .foregroundStyle(CaveFreeSlotCard.ink)
            .padding(.leading, 18)
            .padding(.trailing, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .frame(minHeight: Self.height)
            .background { FreeSlotArt(framing: .band) }
            .clipShape(.rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(MovePressStyle(scale: 0.97))
        .accessibilityIdentifier("placement-open")
    }

    static let height: CGFloat = 64
}

/// A slot or a card giving way under the finger.
struct MovePressStyle: ButtonStyle {
    var scale: CGFloat = 0.93

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

#Preview {
    OpenCellarCard(cellarName: "Placard", onTap: {})
        .padding()
}
