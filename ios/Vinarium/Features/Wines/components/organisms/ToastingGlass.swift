import SwiftUI

/// The glass on the disc of a bottle that ends its history tasted. When the disc comes on
/// screen (the sheet opening included), when it takes over from the other layout, and on
/// each `replay`, the glass splits in two, the two glasses clink once with a short flash
/// and come back to the single glass, in 0.86 s. It never loops; with Reduce Motion, or
/// while its layout is hidden, it stays the still glass. Pure: the timeline says when.
struct ToastingGlass: View {
    /// Whether the layout holding this disc is the one on screen.
    let isActive: Bool
    /// Bumped by a tap on a disc already on screen.
    var replay = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false
    @State private var play = 0

    var body: some View {
        Group {
            if reduceMotion || !isActive || !visible {
                Frame(ms: 0)
            } else {
                KeyframeAnimator(initialValue: 0.0, trigger: play) { ms in
                    Frame(ms: ms)
                } keyframes: { _ in
                    MoveKeyframe(0.0)
                    LinearKeyframe(860.0, duration: 0.86)
                }
                // A layout coming in fades in over 150 ms: the first clink waits for it.
                .task(id: replay) {
                    if play == 0 {
                        try? await Task.sleep(for: .milliseconds(150))
                    }
                    guard !Task.isCancelled else { return }
                    play &+= 1
                }
                .onDisappear { play = 0 }
            }
        }
        .onScrollVisibilityChange(threshold: 0.65) { visible = $0 }
        .accessibilityHidden(true)
    }

    /// One moment of the gesture, `ms` from 0 to 860; both ends draw the plain glass.
    private struct Frame: View {
        let ms: Double

        private func phase(_ start: Double, _ end: Double) -> Double {
            min(1, max(0, (ms - start) / (end - start)))
        }

        private func ease(_ start: Double, _ end: Double) -> Double {
            let t = phase(start, end)
            return t * t * (3 - 2 * t)
        }

        var body: some View {
            // Split apart, strike (stopping on contact), rebound, then close back.
            let split = ease(0, 185)
            let strike = pow(phase(185, 345), 1.8)
            let rebound = 1 - pow(1 - phase(378, 515), 3)
            let close = ease(525, 765)
            let distance = (7.85 * split - 2.05 * strike + 1.55 * rebound) * (1 - close)
            let tilt = (-6 * split + 32 * strike - 23 * rebound) * (1 - close)
            let lift = (0.95 * split - 1.7 * strike + 1.35 * rebound) * (1 - close)
            let size = 1 - 0.17 * split + 0.21 * ease(535, 765) - 0.04 * ease(765, 860)
            let flash = ease(345, 373) - ease(408, 555)

            ZStack {
                // The glass itself stays on screen through the whole gesture.
                glass
                    .scaleEffect(size)
                    .rotationEffect(.degrees(tilt))
                    .offset(x: -distance, y: lift)
                glass
                    .scaleEffect(size)
                    .rotationEffect(.degrees(-tilt))
                    .offset(x: distance, y: lift)
                    .opacity(ease(65, 145) - ease(550, 660))
                ForEach(-1...1, id: \.self) { ray in
                    Capsule()
                        .frame(width: 1.35, height: 3.2)
                        .scaleEffect(0.5 + flash * 0.5)
                        .offset(y: -4.7 - 2.1 * ease(345, 535))
                        .rotationEffect(.degrees(Double(ray) * 47))
                        .offset(y: -6.9)
                        .opacity(flash)
                }
            }
            .frame(width: 38, height: 38)
        }

        private var glass: some View {
            Image(systemName: "wineglass")
                .font(.system(size: 15, weight: .semibold))
        }
    }
}

#Preview("Toasting glass") {
    @Previewable @State var replay = 0
    ScrollView {
        Button { replay &+= 1 } label: {
            ToastingGlass(isActive: true, replay: replay)
                .foregroundStyle(.white)
                .background(Color.wine, in: .circle)
        }
        .buttonStyle(.plain)
        .padding(32)
    }
}
