import SwiftUI

/// The photo the bottle was read from, whole, to check what the label says.
struct ScanLabelSheet: View {
    let photo: UIImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Image(uiImage: photo)
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: 16))
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Étiquette")
                .navigationTitle("Étiquette")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) { dismiss() }
                    }
                }
        }
    }
}

#Preview {
    ScanLabelSheet(photo: UIImage(named: "etiquette.jpg") ?? UIImage())
}
