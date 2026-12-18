import SwiftUI

struct ConsumptionSheet: View {
    let onConfirm: (Date, Int?, String?, [TastingCompanion]) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var consumedDate = Date()
    @State private var rating: Int = 0
    @State private var tastingNotes = ""
    @State private var contacts: [TastingCompanion]
    @State private var showContactPicker = false
    @FocusState private var focusedField: Field?

    private enum Field { case notes }

    init(contacts: [TastingCompanion] = [], onConfirm: @escaping (Date, Int?, String?, [TastingCompanion]) async -> Void) {
        _contacts = State(initialValue: contacts)
        self.onConfirm = onConfirm
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Label("Avec", systemImage: "person.2")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            showContactPicker = true
                        } label: {
                            Label("Ajouter", systemImage: "plus.circle")
                        }
                    }
                    ForEach(contacts, id: \.name) { contact in
                        HStack {
                            Text(verbatim: contact.name)
                            Spacer()
                            Button {
                                contacts.removeAll { $0 == contact }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        InteractiveStarRating(rating: $rating)
                    }
                    .padding(.vertical, 4)
                    HStack {
                        Label("Date", systemImage: "calendar")
                            .foregroundStyle(.secondary)
                        Spacer()
                        DatePicker(
                            "",
                            selection: $consumedDate,
                            in: ...Date(),
                            displayedComponents: .date
                        )
                        .labelsHidden()
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Label("Commentaires", systemImage: "text.quote")
                            .foregroundStyle(.secondary)

                        TextField("Vos impressions, arômes, accords...", text: $tastingNotes, axis: .vertical)
                            .focused($focusedField, equals: .notes)
                            .lineLimit(3...6)
                    }
                    .padding(.vertical, 4)
                    .id(Field.notes)
                }

                
            }
            .navigationTitle("Consommation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    AsyncToolbarButton(title: "Confirmer", systemImage: "checkmark") {
                        await onConfirm(
                            consumedDate,
                            rating > 0 ? rating : nil,
                            tastingNotes.isEmpty ? nil : tastingNotes,
                            contacts
                        )
                    }
                    .accessibilityIdentifier("confirm-consumption-button")
                }
            }
            .animation(.default, value: rating)
            .sheet(isPresented: $showContactPicker) {
                ContactPicker(includeThumbnail: true) { contact in
                    contacts.select(contact)
                }
            }
        }
        .keyboardRaisedDetent(resting: .height(550), editing: focusedField, text: tastingNotes)
    }

}

#Preview {
    ConsumptionSheet { _, _, _, _ in }
}
