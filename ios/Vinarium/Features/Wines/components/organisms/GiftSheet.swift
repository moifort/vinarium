import SwiftUI

struct GiftSheet: View {
    let onConfirm: (Date, String?) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var giftedDate = Date()
    @State private var recipientName = ""
    @State private var recipient: TastingCompanion?
    @Environment(KnownPeople.self) private var known: KnownPeople?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Label("Date", systemImage: "calendar")
                            .foregroundStyle(.secondary)
                        Spacer()
                        DatePicker(
                            "",
                            selection: $giftedDate,
                            in: ...Date(),
                            displayedComponents: .date
                        )
                        .labelsHidden()
                    }
                    PersonField(role: .recipient, name: $recipientName, onPick: { recipient = $0 }) {
                        Label("Destinataire", systemImage: "person")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Offrir")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    AsyncToolbarButton(title: "Confirmer", systemImage: "checkmark") {
                        let name = recipientName.trimmingCharacters(in: .whitespacesAndNewlines)
                        await onConfirm(giftedDate, name.isEmpty ? nil : name)
                        if !name.isEmpty {
                            let portrait = recipient?.name == name ? recipient?.thumbnail : nil
                            known?.remember([.init(name: name, thumbnail: portrait)], as: .recipient)
                        }
                    }
                    .accessibilityIdentifier("confirm-gift-button")
                }
            }
        }
        // Room for the people already named, once there are any.
        .presentationDetents([.height(known?.people.isEmpty == false ? 355 : 250)])
    }
}

#Preview {
    GiftSheet { _, _ in }
        .environment(KnownPeople.preview)
}
