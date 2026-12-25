import SwiftUI

/// The form row that asks for a person: its field, and under it the people already named
/// on a bottle, whoever is likeliest for this part first. Typing narrows them. With nobody
/// known yet, the row is its field alone.
struct PersonRow<Content: View>: View {
    let role: PersonRole
    /// What the field holds. It narrows nothing when it is a whole known name, or the name
    /// it settled on, at opening or from the contacts: the others stay one tap away.
    var typed = ""
    var settled = ""
    let chosen: [String]
    let onTap: (TastingCompanion) -> Void
    @ViewBuilder let field: Content

    @Environment(KnownPeople.self) private var known: KnownPeople?
    /// Settled when the row opens, so nobody moves under the finger.
    @State private var order: [String] = []

    private var shown: [TastingCompanion] {
        let known = known?.people ?? []
        let people = Dictionary(known.map { ($0.name, $0) }) { first, _ in first }
        let names = order.isEmpty ? known.suggested(for: role, chosen: chosen) : order
        return names.narrowed(by: typed == settled ? "" : typed).compactMap { people[$0]?.companion }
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
            settle()
            known?.refresh()
        }
        .onChange(of: known?.people.map(\.name)) { withAnimation { settle() } }
    }

    private func settle() {
        guard let known else { return }
        let new = known.people.suggested(for: role, chosen: chosen).filter { !order.contains($0) }
        order = new.filter(chosen.contains) + order + new.filter { !chosen.contains($0) }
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
