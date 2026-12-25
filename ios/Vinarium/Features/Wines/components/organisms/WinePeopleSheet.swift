import SwiftUI

/// Edit a single field without resubmitting the rest of the tasting or bottle.
struct WinePeopleSheet: View {
    enum Target: String, Identifiable {
        case giver, company
        var id: String { rawValue }
        var title: LocalizedStringKey { self == .giver ? "Offert par" : "Dégusté avec" }
        var role: PersonRole { self == .giver ? .giver : .companion }
    }

    let target: Target
    /// Whether confirming an empty name takes the giver away.
    private let canClearGiver: Bool
    private let initialPeople: [TastingCompanion]
    let onConfirm: ([TastingCompanion]) async -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(KnownPeople.self) private var known: KnownPeople?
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
            return [.init(name: candidate, thumbnail: giver?.name == candidate ? giver?.thumbnail : known?.portrait(of: candidate))]
        }
        return candidate.isEmpty || people.names.contains(candidate) ? people : people + [.init(name: candidate, thumbnail: known?.portrait(of: candidate))]
    }

    var body: some View {
        NavigationStack {
            Form {
                PersonRow(
                    role: target.role, typed: candidate,
                    chosen: target == .giver ? [candidate] : people.names, onTap: tap
                ) {
                    HStack {
                        TextField("Nom", text: $name)
                            .textInputAutocapitalization(.words)
                            .focused($focused)
                            .accessibilityIdentifier("wine-person-name")
                            .onSubmit {
                                if target == .company { addPerson() }
                            }
                        ContactsButton { showPicker = true }
                        if target == .company {
                            Button { addPerson() } label: {
                                Label("Ajouter", systemImage: "plus.circle").labelStyle(.iconOnly)
                            }
                            .buttonStyle(.plain)
                            .disabled(candidate.isEmpty)
                            .accessibilityIdentifier("wine-person-add")
                        }
                    }
                }
                ForEach(people, id: \.name) { person in
                    CompanionRow(person: person) { people.removeAll { $0 == person } }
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
                        let people = names
                        await onConfirm(people)
                        known?.remember(people.filter { !initialPeople.contains($0) }, as: target.role)
                    }
                    .disabled(names == initialPeople || (target == .giver && names.isEmpty && !canClearGiver))
                    .accessibilityIdentifier("wine-people-confirm")
                }
            }
            .onAppear { focused = true }
            .sheet(isPresented: $showPicker) {
                ContactPicker { contact in
                    if target == .company {
                        // A name begun to look for this very contact is not somebody else.
                        if contact.name.matchesName(typed: candidate) { name = "" } else { addPerson() }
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

    /// What was typed only looked for the person: it leaves with the tap.
    private func tap(_ person: TastingCompanion) {
        if target == .company {
            people.toggle(person)
            name = ""
        } else {
            giver = candidate == person.name ? nil : person
            name = giver?.name ?? ""
        }
    }

    private func addPerson() {
        people = names
        name = ""
        focused = true
    }
}

#Preview {
    WinePeopleSheet(target: .company) { _ in }
        .environment(KnownPeople.preview)
}
