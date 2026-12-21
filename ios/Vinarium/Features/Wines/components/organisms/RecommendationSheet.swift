import SwiftUI

struct RecommendationSheet: View {
    let onConfirm: (TastingCompanion?, String?) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var recommenderName = ""
    @State private var selected: TastingCompanion?
    @State private var comment = ""
    @State private var showContactPicker = false
    @FocusState private var focusedField: Field?

    init(initial: RecommendationInfo? = nil, contact: TastingCompanion? = nil, onConfirm: @escaping (TastingCompanion?, String?) async -> Void) {
        _recommenderName = State(initialValue: initial?.recommenderName ?? "")
        _selected = State(initialValue: contact)
        _comment = State(initialValue: initial?.comment ?? "")
        self.onConfirm = onConfirm
    }

    private enum Field { case name, comment }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Label("Conseillé par", systemImage: "person.badge.star")
                            .foregroundStyle(.secondary)
                        TextField("Nom", text: $recommenderName)
                            .textInputAutocapitalization(.words)
                            .focused($focusedField, equals: .name)
                            .accessibilityIdentifier("recommendation-name-field")
                            .multilineTextAlignment(.trailing)
                        Button {
                            showContactPicker = true
                        } label: {
                            Image(systemName: "person.crop.circle")
                                .font(.title2)
                                .foregroundStyle(.blue)
                        }
                        .buttonStyle(.plain)
                    }
                    HStack {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Commentaires", systemImage: "text.quote")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            TextField("Vos impressions, arômes, accords...", text: $comment, axis: .vertical)
                                .focused($focusedField, equals: .comment)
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
                        await onConfirm(
                            name.isEmpty ? nil : .init(name: name, thumbnail: selected?.name == name ? selected?.thumbnail : nil),
                            comment.isEmpty ? nil : comment
                        )
                    }
                    .accessibilityIdentifier("confirm-recommendation-button")
                }
            }
            .sheet(isPresented: $showContactPicker) {
                ContactPicker(includeThumbnail: true) { contact in
                    selected = contact
                    recommenderName = contact.name
                }
            }
        }
        .keyboardRaisedDetent(resting: .medium, editing: focusedField, text: comment)
    }
}

#Preview {
    RecommendationSheet { _, _ in }
}
