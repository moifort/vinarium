import SwiftUI

/// The household member behind a cellar move, drawn to stand beside `CellarTag` and the
/// slot. `MemberBadge` is the lighter one, alone on its line. Only for the others: what
/// you did yourself needs no name.
struct MemberTag: View {
    let name: String
    @ScaledMetric(relativeTo: .footnote) private var scale = 1.0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the usual sizes it stands beside the cellar and slot tags, which do not
        // scale: it only grows once the row stacks its caption.
        let factor = typeSize.isAccessibilitySize ? scale : 1
        HStack(spacing: 3.5 * factor) {
            Image(systemName: "person.fill")
                .font(.system(size: 9 * factor))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(verbatim: name)
                .font(.system(size: 12 * factor, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(Color.primary)
        .padding(.leading, 5.5 * factor)
        .padding(.trailing, 6.5 * factor)
        .frame(minHeight: 20 * factor)
        .background(Color(light: 0x787880, dark: 0x8E8E98).opacity(0.18), in: .rect(cornerRadius: 4))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    VStack(alignment: .leading) {
        MemberTag(name: "Marie")
        MemberTag(name: "Marie-Alexandrine").frame(width: 80)
    }
    .padding()
}
