import SwiftUI

/// Second step of a new cellar: a place without slots, created at once, or a grid
/// whose model and dimensions come next.
struct CellarLayoutPage: View {
    let cellarName: String
    /// The cellar without slots is being created.
    let isCreating: Bool
    let onOpen: () -> Void
    let onGrid: () -> Void
    let onBack: () -> Void

    var body: some View {
        List {
            Section {
                Button(action: onOpen) {
                    row(
                        icon: "square.stack.3d.up", title: "Sans emplacement",
                        caption: "Créer directement « \(cellarName) »"
                    ) {
                        WorkingAccessory()
                    }
                }
                .actionWorking(isCreating)
                .accessibilityIdentifier("cellar-layout-open")
                Button(action: onGrid) {
                    row(
                        icon: "square.grid.3x3", title: "Avec emplacements",
                        caption: "Choisir un modèle ou définir les dimensions"
                    ) {
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                }
                .allowsHitTesting(!isCreating)
                .accessibilityIdentifier("cellar-layout-grid")
            } header: {
                Text("Quel rangement ?")
                    .font(.title2.bold())
                    .foregroundStyle(Color.primary)
                    .textCase(nil)
                    .padding(.bottom, 8)
            }
            .tint(.primary)
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Nouvelle cave")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                ToolbarIconButton(title: "Retour", systemImage: "chevron.left", action: onBack)
                    .allowsHitTesting(!isCreating)
            }
        }
    }

    private func row(
        icon: String, title: LocalizedStringKey, caption: LocalizedStringKey,
        @ViewBuilder accessory: () -> some View
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 29, height: 29)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body).fontWeight(.medium)
                Text(caption).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            accessory()
                .frame(maxHeight: .infinity)
        }
        .contentShape(.rect)
    }
}

#Preview {
    NavigationStack {
        CellarLayoutPage(cellarName: "Placard", isCreating: false, onOpen: {}, onGrid: {}, onBack: {})
    }
}
