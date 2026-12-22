import SwiftUI

struct LabSettingsView: View {
    @AppStorage(HybridLabelStore.preferenceKey) private var hybridEnabled = false

    var body: some View {
        Form {
            Section {
                Toggle("Mode hybride", isOn: $hybridEnabled)
                    .accessibilityIdentifier("lab.hybridLabels")
            } header: {
                Text("Bouteilles")
            } footer: {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Lors des prochains scans, Vinarium conserve uniquement la photo de l’étiquette sur cet iPhone et la place sur la bouteille dessinée.")
                    Text("Si l’étiquette est floue ou mal cadrée, elle reste dessinée.")
                }
            }
        }
        .navigationTitle("Lab")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { LabSettingsView() }
}
