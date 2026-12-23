import SwiftUI

/// Which cellar a grid shows, for the screens that place or move a bottle. Only
/// drawn once the household has two cellars. Nil stands for the primary cellar.
struct CellarSwitcher: View {
    let cellars: [CellarSummary]
    @Binding var selection: String?

    private var placementSelection: Binding<String?> {
        Binding(
            get: { cellars.first { $0.id == selection }?.placementID },
            set: { selection = $0 }
        )
    }

    var body: some View {
        HStack {
            Label("Cave", systemImage: "cabinet")
                .foregroundStyle(.secondary)
            Spacer()
            Picker("Cave", selection: placementSelection) {
                ForEach(cellars) { cellar in
                    Text(cellar.displayName)
                        .tag(cellar.placementID)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("cellar-switcher")
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }
}

#Preview {
    @Previewable @State var selection: String? = "hh_1"
    CellarSwitcher(
        cellars: [
            CellarSummary(id: "hh_1", name: nil, isPrimary: true),
            CellarSummary(id: "garage", name: "Garage", isPrimary: false),
        ],
        selection: $selection
    )
}
