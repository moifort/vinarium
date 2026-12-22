import SwiftUI

/// The cave's selection follows the title, even when a section header or a newly
/// created cellar changes it from outside the strip.
struct CellarStrip: View {
    let cellars: [CellarSummary]
    @Binding var selection: String?
    let onAdd: () -> Void

    private var selectedID: String? {
        cellars.count == 1 ? cellars[0].id : cellars.first { $0.id == selection }?.id
    }

    var body: some View {
        ScrollViewReader { strip in
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    if cellars.count > 1 { chip(nil) }
                    ForEach(cellars) { cellar in chip(cellar) }
                    Button(action: onAdd) {
                        Image(systemName: "plus")
                            .font(.body.weight(.medium))
                            .frame(minWidth: 34, minHeight: 34)
                            .background(Color(.secondarySystemFill), in: .circle)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .foregroundStyle(.tint)
                    .accessibilityLabel("Ajouter une cave")
                    .accessibilityIdentifier("cellar-picker-add")
                }
                .buttonStyle(.plain)
            }
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .onChange(of: selectedID, initial: true) { previous, current in
                withAnimation(previous == current ? nil : .snappy) {
                    strip.scrollTo(current)
                }
            }
        }
    }

    private func chip(_ cellar: CellarSummary?) -> some View {
        let selected = selectedID == cellar?.id
        return Button {
            if !selected { selection = cellar?.id }
        } label: {
            HStack(spacing: 5) {
                if let cellar {
                    Image(symbol: cellar.symbol)
                        .accessibilityHidden(true)
                }
                Text(verbatim: cellar?.displayName ?? String(localized: "Tout"))
                    .lineLimit(1)
            }
            .font(.subheadline.weight(selected ? .bold : .medium))
            .foregroundStyle(selected ? Color(.systemBackground) : .primary)
            .padding(.horizontal, 13)
            .padding(.vertical, 6)
            .frame(maxWidth: 328, minHeight: 34)
            .background(selected ? Color.primary : Color(.secondarySystemFill), in: .capsule)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(cellar.map { "cellar-picker-\($0.id)" } ?? "cellar-picker-all")
        .id(cellar?.id)
    }
}

#Preview {
    @Previewable @State var selected: String? = "reserve"
    CellarStrip(cellars: CellarSummary.previews + [.cupboard], selection: $selected, onAdd: {})
}
