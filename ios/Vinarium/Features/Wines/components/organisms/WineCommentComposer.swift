import SwiftUI

/// The note being corrected stays on the page until the server accepts the edit.
/// Clearing the field and sending removes that note.
struct WineCommentComposer: View {
    let current: String?
    let onCancel: () -> Void
    let onSave: (String?) async -> Bool

    @State private var text: String
    @State private var saving = false
    @FocusState private var focused: Bool

    init(current: String?, onCancel: @escaping () -> Void, onSave: @escaping (String?) async -> Bool) {
        self.current = Self.normalized(current ?? "")
        self.onCancel = onCancel
        self.onSave = onSave
        _text = State(initialValue: current ?? "")
    }

    private var edited: String? { Self.normalized(text) }

    private static func normalized(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Button(action: onCancel) {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Annuler")
            .accessibilityIdentifier("wine-comment-cancel")

            HStack(alignment: .bottom, spacing: 6) {
                TextField("Commentaire", text: $text, axis: .vertical)
                    .lineLimit(1...6)
                    .focused($focused)
                    .padding(.vertical, 7)
                    .accessibilityIdentifier("wine-comment-text")
                Button {
                    guard !saving else { return }
                    saving = true
                    Task {
                        if !(await onSave(edited)) {
                            saving = false
                            focused = true
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 28))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, edited == current ? Color(.systemGray3) : Color(.systemBlue))
                }
                .buttonStyle(.plain)
                .disabled(edited == current)
                .accessibilityLabel("Enregistrer")
                .accessibilityIdentifier("wine-comment-save")
                .padding(.bottom, 3)
            }
            .padding(.leading, 14)
            .padding(.trailing, 4)
            .background(Color(.systemBackground), in: .rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color(.separator)))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
        .disabled(saving)
        .onAppear { focused = true }
    }
}

#Preview {
    WineCommentComposer(current: "Une finale sur le cassis.", onCancel: {}, onSave: { _ in false })
}
