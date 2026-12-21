import SwiftUI

/// Edit a single field without resubmitting the rest of the tasting or bottle.
struct WinePeopleSheet: View {
    enum Target: String, Identifiable {
        case giver, company
        var id: String { rawValue }
        var title: LocalizedStringKey { self == .giver ? "Offert par" : "Dégusté avec" }
    }

    let target: Target
    /// Whether confirming an empty name takes the giver away.
    private let canClearGiver: Bool
    private let initialPeople: [TastingCompanion]
    let onConfirm: ([TastingCompanion]) async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var giver: TastingCompanion?
    @State private var people: [TastingCompanion]
    @State private var showPicker = false
    @FocusState private var focused: Bool

    init(target: Target, contacts: [TastingCompanion] = [], canClearGiver: Bool = false, onConfirm: @escaping ([TastingCompanion]) async -> Void) {
        self.target = target
        self.canClearGiver = canClearGiver
        self.onConfirm = onConfirm
        let initial = target == .company ? contacts : []
        initialPeople = contacts
        _name = State(initialValue: target == .giver ? contacts.first?.name ?? "" : "")
        _giver = State(initialValue: target == .giver ? contacts.first : nil)
        _people = State(initialValue: initial)
    }

    private var candidate: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var names: [TastingCompanion] {
        if target == .giver {
            guard !candidate.isEmpty else { return [] }
            return [.init(name: candidate, thumbnail: giver?.name == candidate ? giver?.thumbnail : nil)]
        }
        return candidate.isEmpty || people.names.contains(candidate) ? people : people + [.init(name: candidate)]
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
                ForEach(people, id: \.name) { person in
                    HStack {
                        CompanionAvatars(people: [person], size: 34, border: .clear)
                        Text(verbatim: person.name)
                        Spacer()
                        Button { people.removeAll { $0 == person } } label: {
                            Label("Supprimer", systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(Text(verbatim: person.name))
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
                    .disabled(names == initialPeople || (target == .giver && names.isEmpty && !canClearGiver))
                    .accessibilityIdentifier("wine-people-confirm")
                }
            }
            .onAppear { focused = true }
            .sheet(isPresented: $showPicker) {
                ContactPicker(includeThumbnail: true) { contact in
                    if target == .company {
                        addPerson()
                        people.select(contact)
                    } else {
                        giver = contact
                        name = contact.name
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
