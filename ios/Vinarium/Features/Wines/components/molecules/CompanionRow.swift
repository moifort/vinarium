import SwiftUI

/// Someone the bottle was tasted with, and the button that takes them away.
struct CompanionRow: View {
    let person: TastingCompanion
    let onRemove: () -> Void

    var body: some View {
        HStack {
            CompanionAvatars(people: [person], size: 34, border: .clear)
            Text(verbatim: person.name)
            Spacer()
            Button(action: onRemove) {
                Label("Supprimer", systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(verbatim: person.name))
            .accessibilityIdentifier("wine-person-remove")
        }
    }
}

#Preview {
    Form { CompanionRow(person: .init(name: "Camille Roy"), onRemove: {}) }
}
