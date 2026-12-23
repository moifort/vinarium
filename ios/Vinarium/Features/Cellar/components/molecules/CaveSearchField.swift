import SwiftUI

/// The search capsule of the sheets that look for a slot, drawn as the cave's own.
struct CaveSearchField: View {
    let prompt: LocalizedStringKey
    @Binding var text: String
    let identifier: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $text)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityIdentifier(identifier)
            if !text.isEmpty {
                Button("Effacer", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 13)
        .frame(minHeight: 44)
        .background(Color(.secondarySystemFill), in: .capsule)
    }
}

#Preview {
    @Previewable @State var empty = ""
    @Previewable @State var typed = "A1"
    VStack {
        CaveSearchField(prompt: "Vin, domaine ou place (A1)", text: $empty, identifier: "empty")
        CaveSearchField(prompt: "Vin, domaine ou place (A1)", text: $typed, identifier: "typed")
    }
    .padding()
}
