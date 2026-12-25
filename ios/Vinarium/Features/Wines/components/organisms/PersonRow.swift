import SwiftUI

/// The form row that asks for a person: its field, and under it the people already named
/// on a bottle, whoever is likeliest for this part first. Typing narrows them. With nobody
/// known yet, the row is its field alone.
struct PersonRow<Content: View>: View {
    let role: PersonRole
    /// What the field holds. A complete known name narrows nothing: the others stay one tap away.
    var typed = ""
    let chosen: [String]
    let onTap: (TastingCompanion) -> Void
    @ViewBuilder let field: Content

    @Environment(KnownPeople.self) private var known: KnownPeople?
    /// Settled when the row opens, so nobody moves under the finger.
    @State private var order: [String] = []
    /// The name the field opened with narrows nothing either.
    @State private var opened: String?

    private var shown: [TastingCompanion] {
        let people = Dictionary((known?.people ?? []).map { ($0.name, $0) }) { first, _ in first }
        let ordered = order.compactMap { people[$0]?.companion }
        guard !typed.isEmpty, typed != opened, people[typed] == nil else { return ordered }
        return ordered.filter { $0.name.matchesName(typed: typed) }
    }

    var body: some View {
        VStack(spacing: 10) {
            field
            if !shown.isEmpty {
                PersonShortcuts(people: shown, chosen: chosen, onTap: onTap)
                    // The faces scroll to the edges of the card.
                    .padding(.horizontal, -20)
            }
        }
        .onAppear {
            if opened == nil { opened = typed }
            settle()
            known?.refresh()
        }
        .onChange(of: known?.people.map(\.name)) { withAnimation { settle() } }
    }

    private func settle() {
        guard let known else { return }
        order += known.people.suggested(for: role, chosen: chosen).filter { !order.contains($0) }
    }
}

#Preview {
    @Previewable @State var name = ""
    Form {
        PersonRow(role: .giver, typed: name, chosen: [name], onTap: { name = $0.name }) {
            TextField("Nom", text: $name)
        }
    }
    .environment(KnownPeople.preview)
}
