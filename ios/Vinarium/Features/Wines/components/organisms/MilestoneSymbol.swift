import SwiftUI

/// The symbol on a disc of the history, with a gesture that tells its step
/// (`MilestoneGesture`: a bottle into the bag, the arrow into the tray or out of it, the
/// arrows sliding past, a heart out of the gift, a bottle lighting up in its cellar), or a native symbol
/// effect for the steps without one (the drinking window, attachments). It plays once when the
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
        animated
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

    @ViewBuilder private var animated: some View {
        if let gesture = MilestoneGesture(symbol: symbol) {
            // The traced pieces at rest too, so the gesture ends on what it started from.
            KeyframeAnimator(initialValue: 0.0, trigger: trigger) { ms in
                gesture.frame(at: ms)
            } keyframes: { _ in
                MoveKeyframe(0.0)
                LinearKeyframe(gesture.duration, duration: gesture.duration / 1000)
            }
        } else if symbol == "paperclip" {
            image.symbolEffect(.wiggle.clockwise, options: .nonRepeating, value: trigger)
        } else {
            image.symbolEffect(.bounce.down, options: .nonRepeating, value: trigger)
        }
    }
}

