import SwiftUI

/// Moving a bottle, from either end: a bottle is known and its new slot is looked for,
/// or a free slot is known and the bottle to put there is. Both list the cellar's slots
/// in one shape and find them by wine, producer or slot; a tap asks to confirm. Towards a
/// cellar without slots there is nothing to choose: one button puts the bottle there.
struct BottleMovePage: View {
    let purpose: Purpose
    let choices: [SlotChoice]
    /// The name of the cellar listed, the second line of a free slot.
    let cellarName: String
    /// The household's cellars; a switcher shows once there are two.
    var cellars: [CellarSummary] = []
    var selectedCellarId: Binding<String?> = .constant(nil)
    /// The cellar listed keeps no slots.
    var isOpenCellar = false
    /// The confirmation's failure and its working state.
    let mover: ErrorPresenter
    let onClose: () -> Void
    var onMoveToOpenCellar: () async -> Void = {}
    let onConfirm: (SlotChoice) async -> Void

    enum Purpose: Equatable {
        /// `position` is where the bottle stands; `isHere` when the cellar listed holds it.
        case place(wine: SlotChoice.Bottle, position: BottlePlace, isHere: Bool)
        case fill(label: String)
    }

    @State private var search = ""
    @State private var pending: SlotChoice?

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                SlotSheetHeader(title: title, subtitle: subtitle, onClose: onClose)
                if !(isPlacing && isOpenCellar) {
                    CaveSearchField(prompt: prompt, text: $search, identifier: "slot-search")
                }
                if cellars.count > 1 {
                    CellarSwitcher(cellars: cellars, selection: selectedCellarId)
                        .padding(.horizontal, -8)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 26)
            if isPlacing, isOpenCellar { openDestination } else { list }
        }
        .background(Color(.systemGroupedBackground))
        .sheet(item: $pending) { choice in
            MoveConfirmationPage(
                move: move(to: choice), isWorking: mover.isRunning,
                onClose: { pending = nil },
                onConfirm: { Task { await onConfirm(choice) } }
            )
            .interactiveDismissDisabled(mover.isRunning)
            .errorAlert(mover)
        }
    }

    /// The cellar without slots: the bottle goes in, or is there already.
    private var openDestination: some View {
        VStack {
            if case let .place(_, _, isHere) = purpose, isHere {
                Label("Déjà dans cette cave", systemImage: "square.stack.3d.up")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)
            } else {
                OpenCellarButton(cellarName: cellarName, isWorking: mover.isRunning) {
                    Task { await onMoveToOpenCellar() }
                }
                .errorAlert(mover)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var list: some View {
        let matches = SlotChoice.matches(search, in: choices, includesFree: isPlacing)
        return List {
            ForEach(matches) { match in
                Button { pending = match.choice } label: {
                    SlotChoiceRow(
                        label: match.choice.slotlessIn == nil ? .slot(match.choice.label) : nil,
                        title: match.choice.bottle?.name ?? String(localized: "Place libre"),
                        subtitle: match.choice.bottle.map { $0.detail ?? cellarName } ?? cellarName,
                        isNamed: match.isNamed,
                        count: match.choice.count,
                        trailing: trailing(match.choice)
                    )
                }
                .buttonStyle(.plain)
                .allowsHitTesting(canChoose(match.choice))
                .accessibilityIdentifier("move-\(match.choice.id)")
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 14, for: .scrollContent)
        .scrollDismissesKeyboard(.immediately)
        .overlay {
            if matches.isEmpty {
                if search.isEmpty {
                    ContentUnavailableView("Cave vide", systemImage: "cabinet.fill")
                } else {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
    }

    private var isPlacing: Bool {
        if case .place = purpose { return true }
        return false
    }

    private var title: String {
        switch purpose {
        case .place: String(localized: "Déplacer")
        case let .fill(label): String(localized: "Déplacer vers \(label)")
        }
    }

    private var subtitle: String {
        switch purpose {
        case let .place(wine, position, _): "\(wine.name) · \(position.text)"
        case .fill: String(localized: "Choisir une bouteille de la cave.")
        }
    }

    private var prompt: LocalizedStringKey {
        isOpenCellar ? "Vin, domaine" : isPlacing ? "Place (A1), vin ou domaine" : "Vin, domaine ou place (A1)"
    }

    private func isCurrent(_ choice: SlotChoice) -> Bool {
        guard case let .place(wine, _, isHere) = purpose else { return false }
        return isHere && choice.bottle?.id == wine.id
    }

    private func canChoose(_ choice: SlotChoice) -> Bool {
        isPlacing ? !isCurrent(choice) : choice.bottle != nil
    }

    private func trailing(_ choice: SlotChoice) -> SlotChoiceRow.Trailing {
        guard isPlacing else { return choice.bottle == nil ? .none : .open }
        if isCurrent(choice) { return .here }
        return choice.bottle == nil ? .move : .swap
    }

    private func move(to choice: SlotChoice) -> MoveConfirmationPage.Move {
        switch purpose {
        case let .place(wine, position, _):
            .init(bottle: wine, from: position, to: .slot(choice.label), traded: choice.bottle)
        case let .fill(label):
            .init(
                bottle: choice.bottle ?? .init(id: choice.id, name: choice.label, detail: nil),
                from: choice.place, to: .slot(label), traded: nil
            )
        }
    }
}

/// The confirmation of a move: who goes where, and who comes back in a swap.
struct MoveConfirmationPage: View {
    let move: Move
    let isWorking: Bool
    let onClose: () -> Void
    let onConfirm: () -> Void

    struct Move: Equatable {
        let bottle: SlotChoice.Bottle
        let from: BottlePlace
        let to: BottlePlace
        /// The bottle standing at the destination, sent back to `from`.
        let traded: SlotChoice.Bottle?
    }

    @State private var height: CGFloat = 280

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SlotSheetHeader(
                    title: move.traded == nil
                        ? String(localized: "Déplacer la bouteille ?")
                        : String(localized: "Échanger les bouteilles ?"),
                    subtitle: "\(move.bottle.name) · \(move.from.text) → \(move.to.text)",
                    onClose: onClose
                )
                VStack(spacing: 0) {
                    row(move.bottle, at: move.to)
                    if let traded = move.traded {
                        Divider().padding(.leading, 16)
                        row(traded, at: move.from)
                    }
                }
                .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 22, style: .continuous))
                Button(action: onConfirm) {
                    WorkingLabel {
                        Text(move.traded == nil ? "Déplacer en \(move.to.text)" : "Échanger")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .actionWorking(isWorking)
                .accessibilityIdentifier("move-confirm")
            }
            .padding(20)
            .padding(.top, 8)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
    }

    private func row(_ bottle: SlotChoice.Bottle, at label: BottlePlace) -> some View {
        SlotChoiceRow(label: label, title: bottle.name, subtitle: bottle.detail ?? " ")
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
    }
}

#Preview("Depuis une bouteille") {
    Color.clear.sheet(isPresented: .constant(true)) {
        BottleMovePage(
            purpose: .place(wine: SlotChoice.previews[0].bottle!, position: "A01", isHere: true),
            choices: SlotChoice.previews, cellarName: "Cave du bas",
            mover: ErrorPresenter(), onClose: {}, onConfirm: { _ in }
        )
    }
}

#Preview("Depuis une place libre") {
    Color.clear.sheet(isPresented: .constant(true)) {
        BottleMovePage(
            purpose: .fill(label: "A03"),
            choices: SlotChoice.previews, cellarName: "Cave du bas",
            mover: ErrorPresenter(), onClose: {}, onConfirm: { _ in }
        )
    }
}

#Preview("Vers une cave sans emplacement") {
    Color.clear.sheet(isPresented: .constant(true)) {
        BottleMovePage(
            purpose: .place(wine: SlotChoice.previews[0].bottle!, position: "A01", isHere: false),
            choices: [], cellarName: "Placard", cellars: CellarSummary.withCupboard,
            selectedCellarId: .constant("placard"), isOpenCellar: true,
            mover: ErrorPresenter(), onClose: {}, onConfirm: { _ in }
        )
    }
}

#Preview("Échanger") {
    Color.clear.sheet(isPresented: .constant(true)) {
        MoveConfirmationPage(
            move: .init(
                bottle: SlotChoice.previews[0].bottle!, from: "A01", to: "A02",
                traded: SlotChoice.previews[1].bottle
            ),
            isWorking: false, onClose: {}, onConfirm: {}
        )
    }
}
