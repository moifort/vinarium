import SwiftUI

/// One kind of drink, or all of them: always in reach above the list.
struct KindPills: View {
    @Binding var selection: WinesShowcase.Kind?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                pill(nil, String(localized: "Tout"))
                ForEach(WinesShowcase.Kind.pills) { pill($0, $0.name) }
            }
        }
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    private func pill(_ kind: WinesShowcase.Kind?, _ title: String) -> some View {
        let isSelected = kind == selection
        return Button { selection = kind } label: {
            Text(verbatim: title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isSelected ? Color(.systemBackground) : .primary)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(.fill.tertiary), in: .capsule)
                .frame(height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("winelist-kind-\(kind?.rawValue ?? "all")")
    }
}

#Preview {
    @Previewable @State var kind: WinesShowcase.Kind? = .red
    KindPills(selection: $kind)
}
