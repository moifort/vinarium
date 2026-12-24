import SwiftUI

/// The usual sizes of a wine case, for one that does not say its own. "Autre" starts from
/// a bottle per case, to count from there.
struct CaseSizeChoices: View {
    var cases = 1
    var ground = Color(.secondarySystemBackground)
    let onCount: (Int) -> Void

    private static let ink = Color(light: 0x8B2442, dark: 0xFFFFFF)

    var body: some View {
        HStack(spacing: 7) {
            ForEach([3, 6, 12], id: \.self) { size in
                let count = size * max(cases, 1)
                choice(Text(verbatim: "\(count)")) { onCount(count) }
                    .accessibilityLabel("\(count) bouteilles")
                    .accessibilityIdentifier("case-size-\(size)")
            }
            choice(Text("Autre")) { onCount(max(cases, 1)) }
                .accessibilityIdentifier("case-size-other")
        }
    }

    private func choice(_ label: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            label
                .font(.callout.weight(.semibold))
                .foregroundStyle(Self.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(ground, in: .capsule)
                .contentShape(.capsule)
        }
        // Each capsule answers for itself, even inside a list row.
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack {
        CaseSizeChoices(onCount: { _ in })
        CaseSizeChoices(cases: 2, onCount: { _ in })
    }
    .padding()
}
