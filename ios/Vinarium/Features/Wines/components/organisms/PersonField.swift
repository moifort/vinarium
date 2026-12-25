import SwiftUI

/// One person asked by a form: typed, taken from the contacts, or tapped among those
/// already named on a bottle.
struct PersonField<Title: View>: View {
    let role: PersonRole
    @Binding var name: String
    /// The name the field opened with.
    var initial = ""
    var identifier = "person-name"
    var focus: FocusState<Bool>.Binding?
    /// The person picked, portrait included; `nil` once they are taken away.
    var onPick: (TastingCompanion?) -> Void = { _ in }
    @ViewBuilder let title: Title

    @FocusState private var ownFocus: Bool
    @State private var showContacts = false
    /// The last name that was picked rather than typed.
    @State private var picked: String?

    private var typed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        PersonRow(role: role, typed: typed, settled: picked ?? initial, chosen: [typed], onTap: { person in
            pick(person.name == typed ? nil : person)
        }) {
            HStack {
                title
                TextField("Nom", text: $name)
                    .textInputAutocapitalization(.words)
                    .multilineTextAlignment(.trailing)
                    .focused(focus ?? $ownFocus)
                    .accessibilityIdentifier(identifier)
                ContactsButton { showContacts = true }
                    .foregroundStyle(.blue)
            }
        }
        .sheet(isPresented: $showContacts) {
            ContactPicker { pick($0) }
        }
    }

    private func pick(_ person: TastingCompanion?) {
        name = person?.name ?? ""
        picked = name
        onPick(person)
    }
}

/// Opens the contacts of the phone, beside a field that asks for a name.
struct ContactsButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "person.crop.circle")
                .font(.title2)
                .accessibilityLabel("Contacts")
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    @Previewable @State var name = "Sophie Bernard"
    Form {
        PersonField(role: .giver, name: $name) { Label("Offert par", systemImage: "gift") }
    }
    .environment(KnownPeople.preview)
}
