#if DEBUG
import SwiftUI

/// The gallery's screens of a cellar without slots, a cupboard of spirits beside a grid.
struct DebugCupboard: View {
    let screen: Screen

    enum Screen: String {
        /// The cave tab: every cellar, or `-debugCellar placard | bas | vide | grilleVide`.
        case cupboard
        /// The cupboard holding wines of every colour beside its spirits.
        case cupboardWines
        case cupboardJournal, cupboardLayout, cupboardPlacing, cupboardPlacingOne
        case cupboardMove, cupboardMoveOut, cupboardSettings, cupboardSettingsDetail, cupboardDashboard
    }

    var body: some View {
        switch screen {
        case .cupboard:
            DebugCupboardCave(mode: .cave)
        case .cupboardWines:
            DebugCupboardCave(mode: .cave, cupboard: CellarCuvee.wineCupboard)
        case .cupboardJournal:
            DebugCupboardCave(mode: .journal)
        case .cupboardLayout:
            sheet {
                NavigationStack {
                    CellarLayoutPage(cellarName: "Placard", isCreating: false, onOpen: {}, onGrid: {}, onBack: {})
                }
            }
        case .cupboardPlacing:
            NavigationStack {
                BottlePlacementPage(
                    bottle: BottleToPlace(
                        id: "lagavulin", line: 0, producer: nil, details: BeverageType.spirit.kindLabel(.whisky),
                        look: WineSheetPreview(
                            id: "lagavulin", name: "Lagavulin 16 ans", beverageType: .spirit, subtype: .whisky
                        )
                    ),
                    number: 2, total: 3, cellar: .open(name: "Placard"),
                    cellars: CellarSummary.withCupboard, cellarId: "placard", onAction: { _ in }
                )
            }
        case .cupboardPlacingOne:
            NavigationStack {
                CellarPlacementPage(
                    wineName: "Lagavulin 16 ans", beverageType: .spirit, wineColor: nil, wineVintage: nil,
                    groups: [], suggestedPosition: nil, isPlacing: false, openCellar: "Placard",
                    cellars: CellarSummary.withCupboard, selectedCellarId: .constant("placard"),
                    onPlaceConfirmed: { _ in }
                )
            }
        case .cupboardMove:
            sheet {
                BottleMovePage(
                    purpose: .place(wine: SlotChoice.previews[0].bottle!, position: "Cave principale · A01", isHere: false),
                    choices: [], cellarName: "Placard", cellars: CellarSummary.withCupboard,
                    selectedCellarId: .constant("placard"), isOpenCellar: true,
                    mover: ErrorPresenter(), onClose: {}, onConfirm: { _ in }
                )
            }
        case .cupboardMoveOut:
            sheet {
                BottleMovePage(
                    purpose: .fill(label: "A03"),
                    choices: SlotChoice.movable(in: DebugCupboardCave.cupboardGrid, cellarName: "Placard"),
                    cellarName: "Placard", cellars: CellarSummary.withCupboard,
                    selectedCellarId: .constant("placard"), isOpenCellar: true,
                    mover: ErrorPresenter(), onClose: {}, onConfirm: { _ in }
                )
            }
        case .cupboardSettings:
            NavigationStack { CellarsSettingsView(initialCellars: CellarSummary.withCupboard) }
                .environment(SubscriptionStore())
        case .cupboardSettingsDetail:
            NavigationStack { CellarSettingsView(cellar: .cupboard, onChanged: {}) }
        case .cupboardDashboard:
            NavigationStack { DashboardPage(content: .withCupboard) }
        }
    }

    private func sheet(@ViewBuilder _ content: () -> some View) -> some View {
        let content = content()
        return Color(.systemBackground).sheet(isPresented: .constant(true)) { content }
    }
}

private struct DebugCupboardCave: View {
    @State var mode: CellarDisplayMode
    var cupboard = CellarCuvee.cupboard
    @State private var search = ""
    @State private var selected: String? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-debugCellar"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }()

    /// The grid keeps the first preview cellar's wines; "vide" is a cupboard just created,
    /// "grilleVide" a cellar with slots just created.
    private static let cellars = CellarSummary.withCupboard + [
        CellarSummary(id: "vide", name: "Placard", isPrimary: false, isOpen: true, rows: 1, cols: 1),
        CellarSummary(id: "grilleVide", name: "Garage", isPrimary: false, rows: 6, cols: 6, capacity: 36),
    ].filter { ProcessInfo.processInfo.arguments.contains($0.id) }

    static let cupboardGrid = CellarGrid(
        cellars: CellarSummary.withCupboard,
        bottles: CellarCuvee.cupboard.flatMap { cuvee in
            cuvee.slots.map {
                CellarBottle(
                    wineId: $0.beverageId, cellarId: $0.cellarId, wine: cuvee.wine,
                    rowLabel: $0.rowLabel, colLabel: $0.colLabel, hasSlot: false, createdAt: .now
                )
            }
        },
        rows: 1, cols: 1, suggestion: nil, isOpen: true
    )

    var body: some View {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cards = (CellarCuvee.previews + cupboard).compactMap { cuvee -> CaveCuveeCard.Item? in
            let shown = selected.map { [$0] } ?? ["bas", "placard"]
            let slots = cuvee.slots.filter { shown.contains($0.cellarId) }
            guard !slots.isEmpty else { return nil }
            guard query.isEmpty || "\(cuvee.wine.name) \(cuvee.wine.domain ?? "")".lowercased().contains(query) else { return nil }
            return CaveCuveeCard.Item(
                cuvee: CellarCuvee(key: cuvee.key, wine: cuvee.wine, slots: slots), cellars: Self.cellars
            )
        }
        NavigationStack {
            CellarPage(
                displayMode: $mode, cellars: Self.cellars, selectedCellarId: $selected, search: $search,
                knowsFreeSlots: selected != nil && query.isEmpty, cards: cards,
                events: [
                    .init(id: "3-in", date: .now, isEntry: true, wineId: "3", title: "Lagavulin 16 ans", position: .cellar("Placard")),
                    .init(id: "2-in", date: .now, isEntry: true, wineId: "2", title: "Les Pucelles", position: "A2", producer: "Domaine Leflaive"),
                    .init(id: "4-out", date: .now.addingTimeInterval(-86400), isEntry: false, wineId: "4", title: "Cuvée de l’Océan", position: .cellar("Placard"), memberName: "Marie", producer: "Trois Rivières"),
                ]
            )
        }
    }
}

extension DebugGallery {
    /// A rum of the cupboard, alone there or with a bottle in the grid as well.
    static func cupboardWine(inTwoCellars: Bool) -> WineDetailPage.Content {
        let placed = Date(timeIntervalSince1970: 1_791_000_000)
        let bottles = CellarCuvee.cupboard.first { $0.key == "trois-rivieres" }?.slots ?? []
        let elsewhere = CuveeSlot(beverageId: "grid", cellarId: "bas", row: 1, col: 2, rowLabel: "B", colLabel: 3)
        let wine = UserWineDetail(
            id: "trois-rivieres-1", name: "Cuvée de l’Océan", beverageType: .spirit, color: nil, subtype: .rum,
            domain: "Trois Rivières", vintage: nil, appellation: nil, region: "Martinique", country: "France",
            grapeVarieties: [], alcoholContent: 42, classification: nil, purchasePrice: 34, purchaseDate: "2026-10-03",
            drinkFrom: nil, drinkUntil: nil, notes: nil, giftedBy: nil, createdAt: placed, updatedAt: placed,
            cellar: CellarInfo(
                row: "A", col: 7, dateIn: placed, dateOut: nil, cellarId: "placard", rowIndex: 0, colIndex: 6, hasSlot: false
            ),
            consumption: nil, gift: nil, recommendation: nil,
            moves: [
                CellarMove(kind: .placed, date: placed.addingTimeInterval(86400 * 20), place: .cellar("Placard")),
                CellarMove(kind: .removed, date: placed.addingTimeInterval(86400 * 20), place: "B3"),
                CellarMove(kind: .placed, date: placed, place: "B3"),
            ],
            cuveeSlots: bottles + (inTwoCellars ? [elsewhere] : [])
        )
        return WineDetailView.mapContent(wine, cellars: CellarSummary.withCupboard, isUploadingAttachment: false)
    }
}
#endif
