import SwiftUI

/// The line under the cave's search field: the free slots, counted and shown alone at a
/// tap, and the journal of what is on screen.
struct CaveToolsLine: View {
    let slots: CellarPage.Rails.FreeSlots
    @Binding var freeOnly: Bool
    var onJournal: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .subheadline) private var box = 22.0

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            switch slots {
            case .uncounted: EmptyView()
            case .full:
                Text("Cave pleine")
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("cave-full")
            case let .count(count): checkbox(count)
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Button(action: onJournal) {
                HStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath")
                        .accessibilityHidden(true)
                    Text("Journal")
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .accessibilityIdentifier("cellar-journal")
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func checkbox(_ count: Int) -> some View {
        Button {
            withAnimation(.smooth) { freeOnly.toggle() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: freeOnly ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: box, weight: freeOnly ? .regular : .light))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(freeOnly ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary), Color.accentColor)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                Text("\(count) places libres")
                    .contentTransition(.numericText())
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .accessibilityAddTraits(freeOnly ? .isSelected : [])
        .accessibilityIdentifier("cave-free-only")
    }
}

#Preview {
    @Previewable @State var off = false
    @Previewable @State var on = true
    VStack(spacing: 0) {
        CaveToolsLine(slots: .count(18), freeOnly: $off)
        CaveToolsLine(slots: .count(1), freeOnly: $on)
        CaveToolsLine(slots: .full, freeOnly: $off)
        CaveToolsLine(slots: .uncounted, freeOnly: $off)
    }
    .padding(.horizontal, 20)
}
