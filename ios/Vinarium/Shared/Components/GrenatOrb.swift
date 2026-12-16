import SwiftUI

/// The scan orb: a liquid glass sphere whose garnet folds drift in a 14 s loop, drawn
/// by the Metal port of the validated mockup's shader (Grenat variant). `size` is the
/// visible sphere; the canvas around it is wider so the halo can fade out, and it is
/// transparent, so the orb floats on any backdrop. Reduce Motion holds the mockup's
/// first frame. Purely presentational.
struct GrenatOrb: View {
    /// Visible diameter of the sphere, in points.
    var size: CGFloat = 200

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The mockup's starting phase, also the still frame under Reduce Motion.
    private let firstPhase = 0.10
    /// The shader maps the canvas half-width to 1.76 units and the sphere's radius to
    /// about one: the canvas is 1.76 times the sphere.
    private var canvas: CGFloat { size * 1.76 }

    var body: some View {
        GrenatOrbMetalView(period: 14, firstPhase: firstPhase, stillPhase: reduceMotion ? firstPhase : nil)
            .frame(width: canvas, height: canvas)
            .accessibilityHidden(true)
    }
}

#Preview("On a light background") {
    ZStack {
        Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
        GrenatOrb()
    }
    .preferredColorScheme(.light)
}

#Preview("On a dark background") {
    ZStack {
        Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
        GrenatOrb()
    }
    .preferredColorScheme(.dark)
}
