import SwiftUI

/// The glass at the top of the subscription wall, in the colours of the app icon's ground. As
/// the page comes on screen, the empty glass leans like the icon's, the wine rises in it, and it
/// swings back upright, once, in 1.5 s. With Reduce Motion it is the full, still glass. Pure.
struct WelcomeGlass: View {
    /// False while something still covers the page, the launch curtain: the glass waits, empty.
    var isRevealed = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var play = 0

    private struct Pose {
        var tilt = 0.0
        /// How far up the wine has risen, from 0 to 1.
        var level = 0.0
        var scale = 0.86
    }

    var body: some View {
        Group {
            if reduceMotion {
                glass(Pose(level: 1, scale: 1))
            } else {
                KeyframeAnimator(initialValue: Pose(), trigger: play) { pose in
                    glass(pose)
                } keyframes: { _ in
                    KeyframeTrack(\.scale) {
                        SpringKeyframe(1, duration: 0.5, spring: .bouncy)
                    }
                    KeyframeTrack(\.level) {
                        LinearKeyframe(0, duration: 0.15)
                        CubicKeyframe(1, duration: 0.85)
                    }
                    KeyframeTrack(\.tilt) {
                        CubicKeyframe(15, duration: 0.4)
                        CubicKeyframe(-9, duration: 0.4)
                        CubicKeyframe(4, duration: 0.35)
                        CubicKeyframe(0, duration: 0.35)
                    }
                }
                .task(id: isRevealed) {
                    guard isRevealed, play == 0 else { return }
                    try? await Task.sleep(for: .milliseconds(200))
                    guard !Task.isCancelled else { return }
                    play = 1
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func glass(_ pose: Pose) -> some View {
        ZStack {
            Image(systemName: "wineglass")
            Image(systemName: "wineglass.fill")
                .mask(alignment: .bottom) {
                    Rectangle().scaleEffect(y: pose.level, anchor: .bottom)
                }
        }
        .font(.system(size: 52))
        .foregroundStyle(Self.iconGround)
        .scaleEffect(pose.scale, anchor: .bottom)
        .rotationEffect(.degrees(pose.tilt), anchor: .bottom)
    }

    /// Read off `AppIcon.png`, without its darkest corner, which a black page would swallow.
    private static let iconGround = LinearGradient(
        colors: [Color(hex: 0xC92556), Color(hex: 0xB81A50), Color(hex: 0xA00F4A)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

#Preview("Verre d’accueil") {
    WelcomeGlass().padding(40)
}

#Preview("Encore couvert") {
    WelcomeGlass(isRevealed: false).padding(40)
}
