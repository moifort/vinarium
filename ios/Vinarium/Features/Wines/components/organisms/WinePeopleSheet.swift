import SwiftUI

/// Complete one missing field without resubmitting the rest of the tasting or bottle.
struct WinePeopleSheet: View {
    enum Target: String, Identifiable {
        case giver, company
        var id: String { rawValue }
        var title: LocalizedStringKey { self == .giver ? "Offert par" : "Dégusté avec" }
    }

    let target: Target
    let onConfirm: ([String]) async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var people: [String] = []
    @State private var showPicker = false
    @FocusState private var focused: Bool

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
                    .disabled(names.isEmpty)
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
