import SwiftUI

/// The top of the move's sheet: where the bottle leaves from and where it goes, and the way
/// out, which undoes the move while it still can.
struct MoveHeader: View {
    let route: MoveRoute
    let state: State
    let onClose: () -> Void
    let onUndo: () -> Void

    enum State: Equatable {
        case choosing
        /// The move can be undone for this long.
        case undoable(Duration)
        case writing
    }

    @ScaledMetric(relativeTo: .title3) private var closeSide: CGFloat = 32

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Déplacer")
                    .font(.title2.bold())
                    .tracking(-0.5)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Group {
                    switch state {
                    case .choosing: close
                    case .undoable, .writing: undo
                    }
                }
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
            .frame(minHeight: 46)
            path
                .frame(minHeight: 26)
        }
        .animation(.snappy(duration: 0.25), value: state)
    }

    private var close: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: closeSide, height: closeSide)
                .background(Color(.secondarySystemFill), in: .circle)
                // Touched on 44 pt whatever it is drawn on.
                .contentShape(.rect.inset(by: -max(0, (44 - closeSide) / 2)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Fermer"))
        .accessibilityIdentifier("move-close")
    }

    private var undo: some View {
        Button(action: onUndo) {
            WorkingLabel {
                Text("Annuler")
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 15)
            .frame(height: 36)
            .background {
                if case let .undoable(delay) = state {
                    TimeLeft(duration: delay)
                }
            }
            .background(Color(.secondarySystemFill))
            .clipShape(.capsule)
            .contentShape(.rect.inset(by: -4))
        }
        .buttonStyle(.plain)
        .actionWorking(state == .writing)
        .accessibilityIdentifier("move-undo")
    }

    private var path: some View {
        HStack(spacing: 7) {
            side(route.from)
            Image(systemName: route.isExchange ? "arrow.left.arrow.right" : "arrow.right")
                .font(.system(size: 13, weight: .semibold))
                .opacity(0.8)
                .contentTransition(.symbolEffect(.replace))
            side(route.to)
        }
        .foregroundStyle(MoveThumbnail.Ring.moved.color)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: route.spoken))
        .accessibilityIdentifier("move-route")
    }

    /// A long name is cut, a slot never is.
    private func side(_ side: MoveRoute.Side) -> some View {
        HStack(spacing: 7) {
            if let cellar = side.cellar {
                CellarTag(name: cellar.name, cellarID: cellar.id, large: true)
            }
            switch side.slot {
            case let .at(label):
                HomeWinePosition(position: .slot(label), large: true).fixedSize()
            case .open:
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                    .frame(width: 44, height: 26)
                    .opacity(0.5)
            case nil: EmptyView()
            }
        }
    }
}

/// The time left to undo, running out along the button.
private struct TimeLeft: View {
    let duration: Duration

    @State private var isOver = false

    var body: some View {
        Color(.secondarySystemFill)
            .scaleEffect(x: isOver ? 0 : 1, anchor: .leading)
            .onAppear {
                withAnimation(.linear(duration: duration / .seconds(1))) { isOver = true }
            }
    }
}

#Preview {
    let bas = MoveRoute.Cellar(id: "bas", name: "Cave du bas")
    let garage = MoveRoute.Cellar(id: "garage", name: "Garage de mes parents à Lyon")
    VStack(spacing: 24) {
        MoveHeader(
            route: MoveRoute(from: .init(slot: .at("A01")), to: .init(slot: .open)),
            state: .choosing, onClose: {}, onUndo: {}
        )
        MoveHeader(
            route: MoveRoute(from: .init(cellar: bas, slot: .at("A01")), to: .init(slot: .at("C05")), isExchange: true),
            state: .undoable(.seconds(30)), onClose: {}, onUndo: {}
        )
        MoveHeader(
            route: MoveRoute(from: .init(cellar: bas, slot: .at("A01")), to: .init(cellar: garage, slot: .at("C07"))),
            state: .writing, onClose: {}, onUndo: {}
        )
    }
    .padding(20)
    .background(Color.moveSheet)
}
