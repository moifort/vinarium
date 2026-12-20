import SwiftUI

/// Names a wine the photo read wrong or could not read: the name, the
/// producer, the vintage and the colour, the rest of the reading kept.
struct BottleCorrectionSheet: View {
    let name: String
    let producer: String?
    let vintage: Int?
    let color: WineColor?
    let showsColor: Bool
    let onSave: (_ name: String, _ producer: String?, _ vintage: Int?, _ color: WineColor?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draftName = ""
    @State private var draftProducer = ""
    @State private var draftVintage = ""
    @State private var draftColor: WineColor = .red

    private var trimmedName: String { draftName.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nom du vin", text: $draftName)
                        .accessibilityIdentifier("bottle-correction-name")
                    TextField("Producteur", text: $draftProducer)
                    TextField("Millésime", text: $draftVintage)
                        .keyboardType(.numberPad)
                }
                if showsColor {
                    Section {
                        Picker("Couleur", selection: $draftColor) {
                            ForEach(WineColor.allCases) { color in
                                Text(color.label).tag(color)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
            }
            .navigationTitle("Corriger le vin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    ToolbarIconButton(title: "Enregistrer", systemImage: "checkmark") {
                        onSave(
                            trimmedName,
                            draftProducer.isEmpty ? nil : draftProducer,
                            Int(draftVintage),
                            showsColor ? draftColor : nil
                        )
                        dismiss()
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
        .onAppear {
            draftName = name
            draftProducer = producer ?? ""
            draftVintage = vintage.map { String($0) } ?? ""
            draftColor = color ?? .red
        }
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        BottleCorrectionSheet(
            name: "", producer: nil, vintage: nil, color: nil, showsColor: true,
            onSave: { _, _, _, _ in }
        )
    }
}
