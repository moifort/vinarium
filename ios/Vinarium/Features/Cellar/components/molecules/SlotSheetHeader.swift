import SwiftUI

/// The top of the sheets opened from a slot: what is being done, a line reminding what
/// it is done to, and the way out.
struct SlotSheetHeader: View {
    let title: String
    let subtitle: String
    let onClose: () -> Void

    @ScaledMetric(relativeTo: .title3) private var closeSide: CGFloat = 32

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: title)
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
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
            .accessibilityIdentifier("slot-sheet-close")
        }
    }
}

#Preview {
    SlotSheetHeader(title: "Déplacer", subtitle: "Pavillon Rouge · A01", onClose: {})
        .padding()
}
