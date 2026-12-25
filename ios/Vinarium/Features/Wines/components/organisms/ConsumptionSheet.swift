import SwiftUI

struct ConsumptionSheet: View {
    let onConfirm: (Date, Int?, String?, [TastingCompanion]) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var consumedDate = Date()
    @State private var rating: Int = 0
    @State private var tastingNotes = ""
    @State private var contacts: [TastingCompanion]
    @State private var showContactPicker = false
    private let initialContacts: [TastingCompanion]
    @Environment(KnownPeople.self) private var known: KnownPeople?
    @FocusState private var focusedField: Field?

    private enum Field { case notes }

    init(contacts: [TastingCompanion] = [], onConfirm: @escaping (Date, Int?, String?, [TastingCompanion]) async -> Void) {
        _contacts = State(initialValue: contacts)
        initialContacts = contacts
        self.onConfirm = onConfirm
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PersonRow(role: .companion, chosen: contacts.names, onTap: { contacts.toggle($0) }) {
                        HStack {
                            Label("Avec", systemImage: "person.2")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button {
                                showContactPicker = true
                            } label: {
                                Label("Ajouter", systemImage: "plus.circle")
                            }
                            // The row holds other buttons: only this one answers its tap.
                            .buttonStyle(.borderless)
                        }
                    }
                    ForEach(contacts, id: \.name) { contact in
                        CompanionRow(person: contact) { contacts.removeAll { $0 == contact } }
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
                        known?.remember(contacts.filter { !initialContacts.contains($0) }, as: .companion)
                    }
                    .accessibilityIdentifier("confirm-consumption-button")
                }
            }
            .animation(.default, value: rating)
            .sheet(isPresented: $showContactPicker) {
                ContactPicker { contact in
                    contacts.select(known?.completed(contact) ?? contact)
                }
            }
        }
        .keyboardRaisedDetent(resting: .height(known?.people.isEmpty == false ? 655 : 550), editing: focusedField, text: tastingNotes)
    }

}

#Preview {
    ConsumptionSheet { _, _, _, _ in }
        .environment(KnownPeople.preview)
}
