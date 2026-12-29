import SwiftUI

/// The one sign that a button is waiting on the server, as the App Store's
/// "Get" does: a thin ring turning, in the label's own colour, over a faint
/// track. Never the system `ProgressView` inside a button; page loaders keep
/// theirs.
struct WorkingRing: View {
    @Environment(\.workingRingSize) private var size

    var body: some View {
        let line = max(1.5, size * 0.09)
        TimelineView(.animation) { context in
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9
            ZStack {
                Circle().stroke(.primary.opacity(0.22), lineWidth: line)
                Circle()
                    .trim(from: 0, to: 0.28)
                    .stroke(.primary, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(turn * 360))
            }
        }
        .frame(width: size - line, height: size - line)
        .accessibilityHidden(true)
    }
}

/// A button's label that gives way to the ring while the button works
/// (`actionWorking`). The label stays laid out underneath, faded out, so the
/// button keeps its width.
struct WorkingLabel<Label: View>: View {
    @ViewBuilder let label: () -> Label

    @Environment(\.isActionWorking) private var isWorking

    var body: some View {
        ZStack {
            label().opacity(isWorking ? 0 : 1)
            if isWorking {
                WorkingRing().transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
        .accessibilityAddTraits(isWorking ? .updatesFrequently : [])
    }
}

/// A list row's trailing sign that its action works: the ring alone,
/// nothing at rest.
struct WorkingAccessory: View {
    @Environment(\.isActionWorking) private var isWorking

    var body: some View {
        if isWorking { WorkingRing().transition(.opacity) }
    }
}

extension EnvironmentValues {
    /// The button is waiting on the server and has waited long enough to say so.
    @Entry var isActionWorking = false
    /// The ring's diameter in the button that holds it.
    @Entry var workingRingSize: CGFloat = 18
}

extension View {
    /// The working state every button of the app shares, for a button whose
    /// next step waits on the server (a save, a sign-in, a payment). While
    /// `isWorking` a tap does nothing, but nothing greys and nothing is
    /// `.disabled`: the button keeps its look. After 300 ms only (a shorter
    /// call shows nothing), its label turns into the ring, which then stays
    /// half a second at least. A button that needs no answer never uses it:
    /// it draws its done state on the tap and sends the request behind.
    func actionWorking(_ isWorking: Bool) -> some View {
        modifier(ActionWorking(isWorking: isWorking))
    }
}

private struct ActionWorking: ViewModifier {
    let isWorking: Bool

    @State private var isShown = false
    @State private var shownAt: ContinuousClock.Instant?

    func body(content: Content) -> some View {
        content
            .environment(\.isActionWorking, isShown)
            .allowsHitTesting(!isWorking)
            .task(id: isWorking) { await settleWorking(isWorking, isShown: $isShown, shownAt: $shownAt) }
    }
}

/// The timing every working state shares: the ring shows after 300 ms only
/// and, once on screen, stays half a second at least, so a call settling just
/// past the threshold does not flash it. Run from `.task(id: isWorking)`. A
/// bar button keeps `isShown` in its own state: the bar draws its label from
/// the button alone and never sees an environment value set around it.
@MainActor
func settleWorking(
    _ isWorking: Bool,
    isShown: Binding<Bool>,
    shownAt: Binding<ContinuousClock.Instant?>
) async {
    if isWorking {
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        withAnimation(.bouncy(duration: 0.35)) { isShown.wrappedValue = true }
        shownAt.wrappedValue = .now
    } else if isShown.wrappedValue {
        if let start = shownAt.wrappedValue {
            let left = .milliseconds(500) - (ContinuousClock.now - start)
            if left > .zero { try? await Task.sleep(for: left) }
        }
        guard !Task.isCancelled else { return }
        withAnimation(.bouncy(duration: 0.35)) { isShown.wrappedValue = false }
        shownAt.wrappedValue = nil
    }
}

#Preview("Working") {
    VStack(spacing: 20) {
        Button {} label: { WorkingLabel { Text("Continuer").frame(maxWidth: .infinity) } }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .environment(\.isActionWorking, true)
        List {
            Button {} label: {
                HStack {
                    Text(verbatim: "Se connecter")
                    Spacer()
                    WorkingAccessory()
                }
            }
            .environment(\.isActionWorking, true)
        }
    }
    .padding()
}
