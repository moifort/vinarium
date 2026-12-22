import SwiftUI

/// Names a bottle the photo read wrong or could not read. The bottle and its landscape
/// are redrawn as the words change.
struct BottleCorrectionPage: View {
    enum Action {
        case cancel
        case save(BottleCorrection)
        /// Drops the line, or takes it back.
        case toggle
    }

    let wine: DetectedWine
    let isKept: Bool
    let onAction: (Action) -> Void

    @State private var draft: BottleCorrection
    @FocusState private var focus: Field?

    private enum Field { case name, producer, vintage }

    init(wine: DetectedWine, isKept: Bool, onAction: @escaping (Action) -> Void) {
        self.wine = wine
        self.isKept = isKept
        self.onAction = onAction
        _draft = State(initialValue: BottleCorrection(wine.label))
    }

    private var hero: WineDetailPage.Content.Hero {
        var drawn = wine
        drawn.label = draft.applied(to: wine.label)
        return .of(drawn.look)
    }

    private static let heroHeight: CGFloat = 300

    var body: some View {
        BottleScanSheet(heroHeight: Self.heroHeight) {
            WineHeroScene(hero: hero, height: Self.heroHeight, bottleHeight: 200, bottleTop: 58)
        } content: {
            VStack(spacing: 18) {
                BottleScanSheetTitle(wine.isNamed ? "Corriger la bouteille" : "Identifier la bouteille")
                fields
                if draft.type == .wine { colors }
                if wine.isNamed {
                    Button { onAction(.toggle) } label: {
                        Text(isKept ? "Écarter ce lot" : "Rétablir ce lot")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.wineInk)
                            .frame(minHeight: 44)
                            .padding(.horizontal, 16)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        } dock: {}
        .scrollDismissesKeyboard(.interactively)
        .animation(.smooth(duration: 0.25), value: draft.type)
        .navigationTitle(wine.isNamed ? "Corriger la bouteille" : "Identifier la bouteille")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
            ToolbarItem(placement: .cancellationAction) {
                ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel) { onAction(.cancel) }
            }
            ToolbarItem(placement: .confirmationAction) {
                ToolbarIconButton(title: "Enregistrer", systemImage: "checkmark") { onAction(.save(draft)) }
                    .tint(Color.wineButton)
                    .disabled(!draft.isValid)
                    .accessibilityIdentifier("bottle-correction-save")
            }
        }
    }

    private var fields: some View {
        VStack(spacing: 0) {
            Menu {
                Picker("Type", selection: $draft.type) {
                    ForEach(BeverageType.allCases) { Text($0.label).tag($0) }
                }
            } label: {
                field(Text("Type")) {
                    HStack(spacing: 8) {
                        Text(draft.type.label)
                        Image(systemName: "chevron.down")
                            .font(.footnote.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(Color.wineInk)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("bottle-correction-type")
            Divider()
            field(Text("Nom"), focusing: .name) {
                TextField("Obligatoire", text: $draft.name)
                    .focused($focus, equals: .name)
                    .submitLabel(.done)
                    .accessibilityLabel("Nom")
                    .accessibilityIdentifier("bottle-correction-name")
            }
            Divider()
            field(Text(verbatim: draft.type.producerLabel), focusing: .producer) {
                TextField("Facultatif", text: $draft.producer)
                    .focused($focus, equals: .producer)
                    .submitLabel(.done)
                    .accessibilityLabel(draft.type.producerLabel)
            }
            if draft.type == .wine {
                Divider()
                field(Text("Millésime"), focusing: .vintage) {
                    TextField("Facultatif", text: $draft.vintage)
                        .focused($focus, equals: .vintage)
                        .keyboardType(.numberPad)
                        .onChange(of: draft.vintage) { _, typed in
                            let year = String(typed.filter(\.isASCII).filter(\.isNumber).prefix(4))
                            if year != typed { draft.vintage = year }
                        }
                        .accessibilityLabel("Millésime")
                }
            }
        }
        .autocorrectionDisabled()
        .padding(.leading, 16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 20))
        .padding(.top, 4)
    }

    private func field(
        _ title: Text, focusing target: Field? = nil, @ViewBuilder value: () -> some View
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                title.fixedSize()
                value()
                    .multilineTextAlignment(.trailing)
                    .frame(minWidth: 150, maxWidth: .infinity, alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: 4) {
                title
                value().frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.callout)
        .padding(.trailing, 15)
        .padding(.vertical, 13)
        .frame(minHeight: 55)
        .contentShape(.rect)
        // The whole row brings the keyboard; the menu's row keeps its own tap.
        .simultaneousGesture(TapGesture().onEnded { focus = target }, isEnabled: target != nil)
    }

    private var colors: some View {
        HStack(spacing: 7) {
            ForEach(WineColor.allCases) { color in
                let isChosen = draft.color == color
                Button { draft.color = color } label: {
                    Text(color.label)
                        .font(.subheadline.weight(isChosen ? .semibold : .regular))
                        .foregroundStyle(isChosen ? Color.wineInk : .primary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isChosen ? Color.wineWash : Color(.secondarySystemBackground), in: .capsule)
                        .overlay { if isChosen { Capsule().strokeBorder(Color.wineInk, lineWidth: 1) } }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
    }
}

#Preview("Vin") {
    NavigationStack { BottleCorrectionPage(wine: DetectedWine.mixed[0], isKept: true, onAction: { _ in }) }
}

#Preview("Whisky") {
    NavigationStack { BottleCorrectionPage(wine: DetectedWine.mixed[1], isKept: true, onAction: { _ in }) }
}

#Preview("Illisible") {
    NavigationStack { BottleCorrectionPage(wine: DetectedWine.unreadable[0], isKept: false, onAction: { _ in }) }
}
