import SwiftUI

struct RecommendationSheet: View {
    private let initial: TastingCompanion?
    private let initialName: String
    let onConfirm: (TastingCompanion?, String?) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var recommenderName = ""
    @State private var selected: TastingCompanion?
    @State private var comment = ""
    @FocusState private var nameFocused: Bool
    @FocusState private var commentFocused: Bool
    @Environment(KnownPeople.self) private var known: KnownPeople?

    init(initial: RecommendationInfo? = nil, contact: TastingCompanion? = nil, onConfirm: @escaping (TastingCompanion?, String?) async -> Void) {
        _recommenderName = State(initialValue: initial?.recommenderName ?? "")
        _selected = State(initialValue: contact)
        self.initial = contact
        initialName = initial?.recommenderName ?? ""
        _comment = State(initialValue: initial?.comment ?? "")
        self.onConfirm = onConfirm
    }

    private enum Field { case name, comment }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PersonField(
                        role: .recommender, name: $recommenderName, initial: initialName, identifier: "recommendation-name-field",
                        focus: $nameFocused, onPick: { selected = $0 }
                    ) {
                        Label("Conseillé par", systemImage: "person.badge.plus")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Commentaires", systemImage: "text.quote")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            TextField("Vos impressions, arômes, accords...", text: $comment, axis: .vertical)
                                .focused($commentFocused)
                                .lineLimit(3...6)
                        }
                        .padding(.vertical, 4)
                    
                    }
                    .id(Field.comment)
                }
            }
            .navigationTitle("Conseillé par un ami")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    AsyncToolbarButton(title: "Confirmer", systemImage: "checkmark") {
                        let name = recommenderName.trimmingCharacters(in: .whitespacesAndNewlines)
                        let person: TastingCompanion? = name.isEmpty ? nil : .init(
                            name: name,
                            thumbnail: (selected?.name == name ? selected?.thumbnail : nil) ?? known?.portrait(of: name)
                        )
                        await onConfirm(person, comment.isEmpty ? nil : comment)
                        if let person, person != initial { known?.remember([person], as: .recommender) }
                    }
                    .accessibilityIdentifier("confirm-recommendation-button")
                }
            }
        }
        .keyboardRaisedDetent(resting: .medium, editing: nameFocused ? Field.name : commentFocused ? .comment : nil, text: comment)
    }
}

#Preview {
    RecommendationSheet { _, _ in }
        .environment(KnownPeople.preview)
}
