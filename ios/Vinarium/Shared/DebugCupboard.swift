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
        /// A cellar with slots and wine cases beside them.
        case cupboardCases
        case cupboardJournal, cupboardLayout, cupboardPlacing, cupboardPlacingOne
        case cupboardMove, cupboardMoveOut, cupboardSettings, cupboardSettingsDetail, cupboardDashboard
    }

    var body: some View {
        switch screen {
        case .cupboard:
            DebugCupboardCave()
        case .cupboardWines:
            DebugCupboardCave(cupboard: CellarCuvee.wineCupboard)
        case .cupboardCases:
            CellarPage(
                cellars: [CellarSummary.previews[0]], search: .constant(CaveSearch()), knowsFreeSlots: true,
                cards: CaveCuveeCard.Item.withCases
            )
        case .cupboardJournal:
            DebugCupboardCave(journalShown: true, cellars: HistoryPage.sampleCellars)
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
                let grids = [
                    MoveGrid.sample(cellar: CellarSummary.withCupboard[0], cellars: CellarSummary.withCupboard, cuvees: CellarCuvee.previews),
                    MoveGrid.sample(cellar: CellarSummary.cupboard, cellars: CellarSummary.withCupboard, cuvees: CellarCuvee.cupboard),
                ]
                BottleMoveScreen(
                    purpose: .place(MoveGrid.previewBottle, from: MovePlace(cellarId: "bas", slot: GridSlot(row: 0, col: 0))),
                    cellars: CellarSummary.withCupboard,
                    initialCellarId: "placard",
                    client: .serving(grids)
                )
            }
        case .cupboardMoveOut:
            sheet {
                let grids = [
                    MoveGrid.sample(cellar: CellarSummary.withCupboard[0], cellars: CellarSummary.withCupboard, cuvees: CellarCuvee.previews),
                    MoveGrid.sample(cellar: CellarSummary.cupboard, cellars: CellarSummary.withCupboard, cuvees: CellarCuvee.cupboard),
                ]
                BottleMoveScreen(
                    purpose: .fill(SlotTarget(cellarId: "bas", cellarName: "Cave principale", rowLabel: "A", colLabel: 3)),
                    cellars: CellarSummary.withCupboard,
                    initialCellarId: "placard",
                    client: .serving(grids),
                    undoDelay: ProcessInfo.processInfo.arguments.contains("-debugHoldUndo") ? .seconds(60) : .milliseconds(1800)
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
    @State private var freeOnly = false
    @State var journalShown = false
    var cupboard = CellarCuvee.cupboard
    @State private var search = CaveSearch()
    @State private var selected: String? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-debugCellar"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }()

    /// The grid keeps the first preview cellar's wines; "vide" is a cupboard just created,
    /// "grilleVide" a cellar with slots just created.
    var cellars = CellarSummary.withCupboard + [
        CellarSummary(id: "vide", name: "Placard", isPrimary: false, isOpen: true, rows: 1, cols: 1),
        CellarSummary(id: "grilleVide", name: "Garage", isPrimary: false, rows: 6, cols: 6, capacity: 36),
    ].filter { ProcessInfo.processInfo.arguments.contains($0.id) }

    var body: some View {
        let cards = (CellarCuvee.previews + cupboard).compactMap { cuvee -> CaveCuveeCard.Item? in
            let shown = selected.map { [$0] } ?? ["bas", "placard"]
            let slots = cuvee.slots.filter { shown.contains($0.cellarId) }
            guard !slots.isEmpty else { return nil }
            return CaveCuveeCard.Item(
                cuvee: CellarCuvee(key: cuvee.key, wine: cuvee.wine, slots: slots)
            )
        }
        NavigationStack {
            CellarPage(
                cellars: cellars, selectedCellarId: $selected, search: $search,
                freeOnly: $freeOnly, knowsFreeSlots: true, cards: cards
            ) { action in
                if case .showJournal = action { journalShown = true }
            }
            .sheet(isPresented: $journalShown) {
                JournalScreen(cellar: cellars.first { $0.id == selected }, preview: .sample(cellarID: selected))
            }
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
                CellarMove(kind: .removed, date: placed.addingTimeInterval(86400 * 20), place: "B3", cellar: .init(id: "bas", name: nil)),
                CellarMove(kind: .placed, date: placed, place: "B3", cellar: .init(id: "bas", name: nil)),
            ],
            cuveeSlots: bottles + (inTwoCellars ? [elsewhere] : [])
        )
        return WineDetailView.mapContent(wine, cellars: CellarSummary.withCupboard, isUploadingAttachment: false)
    }
}
#endif
