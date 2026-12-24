import SwiftUI

/// Three waves leaving the lit slots of a small cellar plan when it appears, to point at
/// where the wine stands; then nothing moves. Still under Reduce Motion.
struct SlotPulse: View {
    /// The lit slots, in the plan's coordinates.
    let slots: [CGRect]
    let cornerRadius: CGFloat
    /// How far a wave travels past the edge of its slot.
    let reach: CGSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 1

    var body: some View {
        Waves(slots: slots, cornerRadius: cornerRadius, reach: reach, progress: progress)
            .fill(Color.winePlanLit)
            .opacity(0.55 * (1 - progress))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task {
                guard !reduceMotion else { return }
                // The page finishes sliding in first.
                try? await Task.sleep(for: .milliseconds(450))
                for _ in 0..<3 {
                    guard !Task.isCancelled else { return }
                    progress = 0
                    // One turn of the run loop, so the wave starts from its slot.
                    try? await Task.sleep(for: .milliseconds(20))
                    withAnimation(.easeOut(duration: 1)) { progress = 1 }
                    try? await Task.sleep(for: .milliseconds(1380))
                }
            }
    }

    private struct Waves: Shape {
        let slots: [CGRect]
        let cornerRadius: CGFloat
        let reach: CGSize
        var progress: CGFloat

        var animatableData: CGFloat {
            get { progress }
            set { progress = newValue }
        }

        func path(in rect: CGRect) -> Path {
            var path = Path()
            for slot in slots {
                let wave = slot.insetBy(dx: -reach.width * progress, dy: -reach.height * progress)
                let radius = cornerRadius + min(reach.width, reach.height) * progress
                path.addRoundedRect(in: wave, cornerSize: CGSize(width: radius, height: radius))
            }
            return path
        }
    }
}

#Preview {
    SlotPulse(slots: [CGRect(x: 0, y: 0, width: 10, height: 10)], cornerRadius: 5, reach: CGSize(width: 8, height: 8))
        .frame(width: 10, height: 10)
        .padding(40)
}
