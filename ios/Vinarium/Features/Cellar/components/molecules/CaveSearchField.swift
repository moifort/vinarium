import SwiftUI

/// The search capsule of the move's sheet, drawn as the cave's own. It opens with the
/// keyboard, and its cross puts it away.
struct CaveSearchField: View {
    let prompt: LocalizedStringKey
    @Binding var text: String
    let identifier: String
    let onClose: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $text)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .focused($isFocused)
                .accessibilityIdentifier(identifier)
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.trailing, -13)
            .accessibilityLabel(Text("Fermer la recherche"))
            .accessibilityIdentifier("\(identifier)-close")
        }
        .padding(.horizontal, 13)
        .frame(minHeight: 44)
        .background(Color(.secondarySystemFill), in: .capsule)
        .onAppear { isFocused = true }
    }
}

#Preview {
    @Previewable @State var empty = ""
    @Previewable @State var typed = "A1"
    VStack {
        CaveSearchField(prompt: "Vin, domaine ou place (A1)", text: $empty, identifier: "empty", onClose: {})
        CaveSearchField(prompt: "Vin, domaine ou place (A1)", text: $typed, identifier: "typed", onClose: {})
    }
    .padding()
}
