import SwiftUI

/// Corrects some of the bottle's facts, or all of them, before it is saved. The page keeps
/// its own values until the sheet is confirmed.
struct ScanDetailsSheet: View {
    typealias Field = ScanReviewDraft.Field

    let fields: Set<Field>
    /// What was read of the bottle, which the web search may complete while the sheet is up.
    let reading: ScanReviewDraft
    let onConfirm: (ScanReviewDraft) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: ScanReviewDraft
    @FocusState private var focused: Field?

    init(
        fields: Set<Field>,
        draft: ScanReviewDraft,
        reading: ScanReviewDraft,
        onConfirm: @escaping (ScanReviewDraft) -> Void
    ) {
        self.fields = fields
        self.reading = reading
        self.onConfirm = onConfirm
        _draft = State(initialValue: draft)
    }

    private static let groups: [(title: LocalizedStringKey, fields: [Field])] = [
        ("Informations principales", [.name, .beverageType, .color, .subtype, .producer, .cuvee, .vintage]),
        ("Origine", [.appellation, .region, .country, .classification]),
        ("Détails", [.grapes, .alcohol, .price]),
        ("Garde", [.drinkFrom, .drinkUntil]),
    ]

    /// A fact or two, asked for from their own tile: a low sheet, the keyboard ready.
    private var isShort: Bool { fields.count <= 2 }

    private var title: LocalizedStringKey {
        if fields == [.drinkFrom, .drinkUntil] { return "Garde" }
        if fields.count == 1, let field = fields.first { return "\(label(field))" }
        return "Modifier la fiche"
    }

    var body: some View {
        NavigationStack {
            Form {
                ForEach(Array(Self.groups.enumerated()), id: \.offset) { _, group in
                    let shown = group.fields.filter { fields.contains($0) && $0.applies(to: draft.beverageType) }
                    if !shown.isEmpty {
                        Section {
                            ForEach(shown, id: \.self, content: row)
                        } header: {
                            if !isShort { Text(group.title) }
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    ToolbarIconButton(title: "Confirmer", systemImage: "checkmark") {
                        onConfirm(draft)
                        dismiss()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityIdentifier("review-details-confirm")
                }
            }
        }
        .presentationDetents(isShort ? [.medium, .large] : [.large])
        .onAppear {
            guard isShort else { return }
            focused = Self.groups.flatMap(\.fields).first { fields.contains($0) }
        }
        .onChange(of: reading) { old, new in draft.rebase(from: old, onto: new) }
    }

    // MARK: - Rows

    @ViewBuilder private func row(_ field: Field) -> some View {
        switch field {
        case .name: text(field, $draft.name, id: "review-name-field")
        case .beverageType:
            Picker(selection: $draft.beverageType) {
                ForEach(BeverageType.allCases) { Text($0.label).tag($0) }
            } label: { rowLabel(field) }
            .accessibilityIdentifier("review-beverage-type-picker")
        case .color:
            Picker(selection: $draft.color) {
                ForEach(WineColor.allCases) { Text($0.label).tag($0) }
            } label: { rowLabel(field) }
        case .subtype:
            Picker(selection: $draft.subtype) {
                Text(verbatim: "—").tag(BeverageSubtype?.none)
                ForEach(BeverageSubtype.allowed(for: draft.beverageType)) {
                    Text($0.label(for: draft.beverageType)).tag(BeverageSubtype?.some($0))
                }
            } label: { rowLabel(field) }
        case .producer: text(field, $draft.producer)
        case .cuvee: text(field, $draft.cuvee)
        case .vintage: text(field, $draft.vintage, keyboard: .numberPad)
        case .appellation: text(field, $draft.appellation)
        case .region: text(field, $draft.region)
        case .country: text(field, $draft.country)
        case .classification: text(field, $draft.classification)
        case .grapes: text(field, $draft.grapes)
        case .alcohol: text(field, $draft.alcohol, keyboard: .decimalPad, unit: "% vol")
        case .price:
            text(field, $draft.price, keyboard: .decimalPad, unit: Money.displayCurrencySymbol, id: "review-price-field")
        case .drinkFrom: text(field, $draft.drinkFrom, keyboard: .numberPad)
        case .drinkUntil: text(field, $draft.drinkUntil, keyboard: .numberPad)
        }
    }

    private func text(
        _ field: Field, _ value: Binding<String>,
        keyboard: UIKeyboardType = .default, unit: String? = nil, id: String = ""
    ) -> some View {
        LabeledContent {
            HStack(spacing: 4) {
                TextField(label(field), text: value, prompt: Text("Ajouter"))
                    .keyboardType(keyboard)
                    .multilineTextAlignment(.trailing)
                    .focused($focused, equals: field)
                    .accessibilityIdentifier(id)
                if let unit {
                    Text(verbatim: unit).foregroundStyle(.secondary)
                }
            }
        } label: { rowLabel(field) }
    }

    private func rowLabel(_ field: Field) -> some View {
        Label(label(field), systemImage: Self.symbol(field))
    }

    private func label(_ field: Field) -> String { field.label(for: draft.beverageType) }

    private static func symbol(_ field: Field) -> String {
        switch field {
        case .name: "wineglass"
        case .beverageType: "square.grid.2x2"
        case .color: "paintpalette"
        case .subtype: "tag"
        case .producer: "building.2"
        case .cuvee: "signature"
        case .vintage: "calendar"
        case .appellation: "seal"
        case .region: "map"
        case .country: "globe.europe.africa"
        case .classification: "rosette"
        case .grapes: "leaf"
        case .alcohol: "drop"
        case .price: "eurosign.circle"
        case .drinkFrom: "hourglass.bottomhalf.filled"
        case .drinkUntil: "hourglass.tophalf.filled"
        }
    }
}

#Preview("All") {
    ScanDetailsSheet(fields: Set(ScanReviewDraft.Field.allCases), draft: .preview, reading: .preview) { _ in }
}

#Preview("Drinking window") {
    ScanDetailsSheet(fields: [.drinkFrom, .drinkUntil], draft: .preview, reading: .preview) { _ in }
}
