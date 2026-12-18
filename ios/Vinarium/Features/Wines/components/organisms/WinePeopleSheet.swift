import SwiftUI

/// Edit a single field without resubmitting the rest of the tasting or bottle.
struct WinePeopleSheet: View {
    enum Target: String, Identifiable {
        case giver, company
        var id: String { rawValue }
        var title: LocalizedStringKey { self == .giver ? "Offert par" : "Déguster avec" }
    }

    let target: Target
    private let initialPeople: [String]
    let onConfirm: ([String]) async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var people: [String]
    @State private var showPicker = false
    @FocusState private var focused: Bool

    init(target: Target, contacts: [String] = [], onConfirm: @escaping ([String]) async -> Void) {
        self.target = target
        self.onConfirm = onConfirm
        let initial = target == .company ? contacts : []
        initialPeople = initial
        _people = State(initialValue: initial)
    }

    private var candidate: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var names: [String] {
        candidate.isEmpty || people.contains(candidate) ? people : people + [candidate]
    }

    var body: some View {
        NavigationStack {
            Form {
                HStack {
                    TextField("Nom", text: $name)
                        .textInputAutocapitalization(.words)
                        .focused($focused)
                        .accessibilityIdentifier("wine-person-name")
                        .onSubmit {
                            if target == .company { addPerson() }
                        }
                    Button { showPicker = true } label: {
                        Image(systemName: "person.crop.circle")
                            .font(.title2)
                            .accessibilityLabel("Contacts")
                    }
                    .buttonStyle(.plain)
                    if target == .company {
                        Button { addPerson() } label: {
                            Label("Ajouter", systemImage: "plus.circle").labelStyle(.iconOnly)
                        }
                        .buttonStyle(.plain)
                        .disabled(candidate.isEmpty)
                        .accessibilityIdentifier("wine-person-add")
                    }
                }
                ForEach(people, id: \.self) { person in
                    HStack {
                        Text(verbatim: person)
                        Spacer()
                        Button { people.removeAll { $0 == person } } label: {
                            Label("Supprimer", systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(Text(verbatim: person))
                        .accessibilityIdentifier("wine-person-remove")
                    }
                }
            }
            .navigationTitle(target.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    AsyncToolbarButton(title: "Confirmer", systemImage: "checkmark") {
                        await onConfirm(names)
                    }
                    .disabled(names == initialPeople)
                    .accessibilityIdentifier("wine-people-confirm")
                }
            }
            .onAppear { focused = true }
            .sheet(isPresented: $showPicker) {
                ContactPicker { contact in
                    if target == .company {
                        addPerson()
                        if !people.contains(contact) { people.append(contact) }
                    } else {
                        name = contact
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func addPerson() {
        people = names
        name = ""
        focused = true
    }
}

#Preview {
    WinePeopleSheet(target: .company) { _ in }
}
