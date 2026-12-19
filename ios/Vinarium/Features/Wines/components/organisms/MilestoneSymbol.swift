import SwiftUI

/// The symbol on a disc of the history, with a native symbol effect that tells its step:
/// the arrow drops into the tray for an entry, rises out of it for an exit, the arrows
/// swap for a move, the pin lands for today, the gift wiggles. It plays once when the
/// disc is the present one and comes on screen (or its layout takes over), and on each
/// `replay`. It never loops, and stays still with Reduce Motion. Pure.
struct MilestoneSymbol: View {
    let image: Image
    /// The SF Symbol's name, which picks the effect.
    let symbol: String
    /// Whether the disc plays as it comes on screen: the present, in the layout shown.
    let playsOnAppear: Bool
    /// Bumped by a tap that selects the disc.
    var replay = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false
    @State private var trigger = 0

    var body: some View {
        effect(image)
            .onScrollVisibilityChange(threshold: 0.65) { visible = $0 }
            .task(id: visible && playsOnAppear) {
                guard visible, playsOnAppear, !reduceMotion else { return }
                // A layout coming in fades in over 150 ms: the effect waits for it.
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled else { return }
                trigger &+= 1
            }
            .onChange(of: replay) {
                if !reduceMotion { trigger &+= 1 }
            }
    }

    @ViewBuilder private func effect(_ image: Image) -> some View {
        switch symbol {
        case "tray.and.arrow.down":
            image.symbolEffect(.bounce.down.byLayer, options: .nonRepeating, value: trigger)
        case "tray.and.arrow.up":
            image.symbolEffect(.bounce.up.byLayer, options: .nonRepeating, value: trigger)
        case "arrow.left.arrow.right":
            image.symbolEffect(.wiggle.left.byLayer, options: .nonRepeating, value: trigger)
        case "gift", "paperclip":
            image.symbolEffect(.wiggle.clockwise, options: .nonRepeating, value: trigger)
        default:
            image.symbolEffect(.bounce.down, options: .nonRepeating, value: trigger)
        }
    }
}

#Preview("Milestone symbols") {
    @Previewable @State var replay = 0
    ScrollView {
        HStack(spacing: 20) {
            ForEach(["tray.and.arrow.down", "arrow.left.arrow.right", "tray.and.arrow.up", "gift", "bag"], id: \.self) {
                MilestoneSymbol(image: Image(systemName: $0), symbol: $0, playsOnAppear: true, replay: replay)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.wine, in: .circle)
            }
        }
        .padding(32)
        Button { replay &+= 1 } label: { Text(verbatim: "Replay") }
    }
}
