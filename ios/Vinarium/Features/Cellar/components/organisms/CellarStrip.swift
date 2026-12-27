import SwiftUI

/// The household's cellars, for the one shown to be picked, or all of them. The selection
/// follows the title, when a section header changes it.
struct CellarStrip: View {
    let cellars: [CellarSummary]
    @Binding var selection: String?
    /// All of them can be picked at once.
    var offersAll = true

    private var selectedID: String? {
        cellars.first { $0.id == selection }?.id
    }

    var body: some View {
        ScrollViewReader { strip in
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    if offersAll { chip(nil) }
                    ForEach(cellars) { cellar in chip(cellar) }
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
            .foregroundStyle(selected ? Color(.systemBackground) : Color(.label))
            .padding(.horizontal, 13)
            .padding(.vertical, 6)
            .frame(maxWidth: 328, minHeight: 34)
            .background(selected ? Color(.label) : Color(.secondarySystemFill), in: .capsule)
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
    CellarStrip(cellars: CellarSummary.previews + [.cupboard], selection: $selected)
    CellarStrip(cellars: CellarSummary.previews + [.cupboard], selection: $selected, offersAll: false)
}
