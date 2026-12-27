import Foundation
import os
import Testing

@testable import Vinarium

@MainActor
struct BottleMoveTests {
    private let bas = CellarSummary(id: "bas", name: "Cave du bas", isPrimary: true, rows: 3, cols: 4)
    private let garage = CellarSummary(id: "garage", name: "Garage", isPrimary: false, rows: 2, cols: 4)
    private let placard = CellarSummary(id: "placard", name: "Placard", isPrimary: false, isOpen: true, rows: 1, cols: 1)

    private func bottle(_ id: String, name: String, domain: String? = nil, color: WineColor = .red, type: BeverageType = .wine, subtype: BeverageSubtype? = nil) -> MoveBottle {
        let wine = Wine(
            id: id, name: name, beverageType: type, color: type == .wine ? color : nil,
            subtype: subtype, domain: domain, vintage: type == .wine ? 2020 : nil,
            isInCellar: true, createdAt: .distantPast, updatedAt: .distantPast
        )
        return MoveBottle(id: id, look: MoveBottle.look(of: wine))
    }

    // MARK: - MoveRoute

    @Test func routeHidesCellarNameWhenOnlyOneCellarExists() {
        let route = MoveRoute(
            from: .known(MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            to: .choosing(cellarId: bas.id),
            cellars: [bas]
        )
        #expect(route.from == .init(cellar: nil, slot: .at("A01")))
        #expect(route.to == .init(cellar: nil, slot: .open))

        let moved = MoveRoute(
            from: .known(MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            to: .known(MovePlace(cellarId: bas.id, slot: GridSlot(row: 2, col: 0))),
            isExchange: true,
            cellars: [bas]
        )
        #expect(moved.from == .init(cellar: nil, slot: .at("A01")))
        #expect(moved.to == .init(cellar: nil, slot: .at("C01")))
        #expect(moved.isExchange)
    }

    @Test func routeNamesCellarOnceWithinSameCellarAndTwiceAcrossCellars() {
        let cellars = [bas, garage, placard]
        let sameCellar = MoveRoute(
            from: .known(MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            to: .known(MovePlace(cellarId: bas.id, slot: GridSlot(row: 2, col: 0))),
            cellars: cellars
        )
        #expect(sameCellar.from == .init(cellar: .init(id: bas.id, name: "Cave du bas"), slot: .at("A01")))
        #expect(sameCellar.to == .init(cellar: nil, slot: .at("C01")))

        let acrossCellars = MoveRoute(
            from: .known(MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            to: .known(MovePlace(cellarId: garage.id, slot: GridSlot(row: 1, col: 2))),
            cellars: cellars
        )
        #expect(acrossCellars.from == .init(cellar: .init(id: bas.id, name: "Cave du bas"), slot: .at("A01")))
        #expect(acrossCellars.to == .init(cellar: .init(id: garage.id, name: "Garage"), slot: .at("B03")))

        let toOpen = MoveRoute(
            from: .known(MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            to: .choosing(cellarId: placard.id),
            cellars: cellars
        )
        #expect(toOpen.to == .init(cellar: .init(id: placard.id, name: "Placard"), slot: nil))

        let fromOpen = MoveRoute(
            from: .known(MovePlace(cellarId: placard.id, slot: nil)),
            to: .choosing(cellarId: bas.id),
            cellars: cellars
        )
        #expect(fromOpen.from == .init(cellar: .init(id: placard.id, name: "Placard"), slot: nil))
        #expect(fromOpen.to == .init(cellar: .init(id: bas.id, name: "Cave du bas"), slot: .open))
    }

    // MARK: - MoveGrid & Search

    @Test func gridFiltersFreeSlotsKeepsDestinationAndSearchesSlotsOrWines() {
        let pavillon = bottle("p1", name: "Pavillon Rouge", domain: "Château Margaux")
        let charmes = bottle("c1", name: "Les Charmes", domain: "Domaine Roulot", color: .white)
        let grid = MoveGrid(
            cellars: [bas], cellar: bas, rows: 3, cols: 4,
            slots: [GridSlot(row: 0, col: 0): pavillon, GridSlot(row: 1, col: 2): charmes],
            loose: []
        )
        #expect(grid.freeCount == 10)

        let freeOnly = grid.shownRows(freeOnly: true)
        #expect(freeOnly.map(\.slots.count) == [3, 3, 4])
        #expect(!freeOnly[0].slots.contains(GridSlot(row: 0, col: 0)))

        // Keeping a newly moved slot preserves it even while freeOnly is active.
        let kept = grid.shownRows(freeOnly: true, keeping: GridSlot(row: 0, col: 0))
        #expect(kept[0].slots.contains(GridSlot(row: 0, col: 0)))

        // Slot search matches formatted coordinates including free slots.
        let bySlot = grid.shownRows(search: "c 02")
        #expect(bySlot.map(\.slots) == [[GridSlot(row: 2, col: 1)]])

        // Text search folds accents and matches wine names and domains.
        let byWine = grid.shownRows(search: "chateau margaux")
        #expect(byWine.map(\.slots) == [[GridSlot(row: 0, col: 0)]])

        let byRow = grid.shownRows(search: "b")
        #expect(byRow.map(\.slots.count) == [4])
    }

    @Test func looseKindsOrderWinesByColorBeforeSpiritsAndGroupDuplicates() {
        let whisky1 = bottle("w1", name: "Lagavulin", type: .spirit, subtype: .whisky)
        let whisky2 = bottle("w2", name: "Lagavulin", type: .spirit, subtype: .whisky)
        let white = bottle("b1", name: "Les Charmes", color: .white)
        let red = bottle("r1", name: "Pavillon Rouge", color: .red)
        let grid = MoveGrid(
            cellars: [placard], cellar: placard, rows: 0, cols: 0,
            slots: [:], loose: [whisky1, white, whisky2, red]
        )
        let kinds = grid.looseKinds()
        #expect(kinds.map(\.title) == [WineColor.red.label, WineColor.white.label, BeverageType.spirit.kindLabel(.whisky)])
        #expect(kinds.last?.wines.first?.count == 2)
    }

    // MARK: - MoveLayout

    @Test func layoutFitsUpToEightColumnsAndScrollsWiderCellars() {
        let small = MoveLayout(width: 393, cols: 6)
        #expect(!small.isWide)
        #expect(small.cell.width == 56)

        let eight = MoveLayout(width: 393, cols: 8)
        #expect(!eight.isWide)
        #expect(eight.cell.width == 41)

        let wide = MoveLayout(width: 393, cols: 100)
        #expect(wide.isWide)
        #expect(wide.cell.width == 50)
        #expect(wide.offset(centering: 0, of: 100, in: 393) == 0)
        #expect(wide.offset(centering: 47, of: 100, in: 393) > 2000)
    }

    // MARK: - BottleMoveViewModel

    @Test func tappingFreeSlotMovesAfterUndoDelayAndWritesOnce() async {
        let p1 = bottle("p1", name: "Pavillon Rouge")
        let grid = MoveGrid(cellars: [bas], cellar: bas, rows: 3, cols: 4, slots: [GridSlot(row: 0, col: 0): p1], loose: [])
        let moves = OSAllocatedUnfairLock(initialState: [(String, MovePlace)]())
        let client = BottleMoveClient(
            grid: { _ in grid },
            move: { id, to in moves.withLock { $0.append((id, to)) } }
        )
        let vm = BottleMoveViewModel(
            purpose: .place(p1, from: MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            cellars: [bas], client: client, undoDelay: .milliseconds(20),
            sleep: { _ in try await Task.sleep(for: .milliseconds(5)) }
        )
        await vm.load()
        vm.tap(GridSlot(row: 2, col: 0))

        guard case let .moved(pending) = vm.phase else {
            Issue.record("Expected moved phase")
            return
        }
        #expect(pending.to == MovePlace(cellarId: bas.id, slot: GridSlot(row: 2, col: 0)))
        #expect(pending.traded == nil)
        #expect(vm.flight?.legs.count == 1)
        #expect(vm.grid?.slots[GridSlot(row: 2, col: 0)] == p1)
        #expect(vm.grid?.slots[GridSlot(row: 0, col: 0)] == nil)

        for _ in 0 ..< 50 where vm.phase != .finished(pending) {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(vm.phase == .finished(pending))
        let recorded = moves.withLock { $0 }
        #expect(recorded.count == 1)
        #expect(recorded.first?.0 == "p1")
        #expect(recorded.first?.1 == MovePlace(cellarId: bas.id, slot: GridSlot(row: 2, col: 0)))
    }

    @Test func undoRestoresGridAndNeverCallsServer() async {
        let p1 = bottle("p1", name: "Pavillon Rouge")
        let c1 = bottle("c1", name: "Les Charmes", color: .white)
        let grid = MoveGrid(
            cellars: [bas], cellar: bas, rows: 3, cols: 4,
            slots: [GridSlot(row: 0, col: 0): p1, GridSlot(row: 0, col: 1): c1], loose: []
        )
        let wrote = OSAllocatedUnfairLock(initialState: false)
        let client = BottleMoveClient(
            grid: { _ in grid },
            move: { _, _ in wrote.withLock { $0 = true } }
        )
        let vm = BottleMoveViewModel(
            purpose: .place(p1, from: MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            cellars: [bas], client: client, undoDelay: .seconds(5)
        )
        await vm.load()
        vm.tap(GridSlot(row: 0, col: 1))
        #expect(vm.route.isExchange)
        #expect(vm.flight?.legs.count == 2)
        #expect(vm.grid?.slots[GridSlot(row: 0, col: 1)] == p1)
        #expect(vm.grid?.slots[GridSlot(row: 0, col: 0)] == c1)

        vm.undo()
        #expect(vm.phase == .choosing)
        #expect(vm.grid?.slots[GridSlot(row: 0, col: 0)] == p1)
        #expect(vm.grid?.slots[GridSlot(row: 0, col: 1)] == c1)
        #expect(vm.flight?.legs.count == 2)
        try? await Task.sleep(for: .milliseconds(30))
        #expect(!wrote.withLock { $0 })
    }

    @Test func tappingAnotherBottleOfSameWineSwitchesOriginWithoutMoving() async {
        let p1 = bottle("p1", name: "Pavillon Rouge")
        let p2 = bottle("p2", name: "Pavillon Rouge")
        let grid = MoveGrid(
            cellars: [bas], cellar: bas, rows: 3, cols: 4,
            slots: [GridSlot(row: 0, col: 0): p1, GridSlot(row: 1, col: 1): p2], loose: []
        )
        let vm = BottleMoveViewModel(
            purpose: .place(p1, from: MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            cellars: [bas], client: .serving([grid])
        )
        await vm.load()
        vm.tap(GridSlot(row: 1, col: 1))

        #expect(vm.phase == .choosing)
        #expect(vm.ringedBottleId == "p2")
        #expect(vm.origin == MovePlace(cellarId: bas.id, slot: GridSlot(row: 1, col: 1)))
        #expect(vm.route.from.slot == .at("B02"))
    }

    @Test func slotTakenMeanwhileReturnsBottleAndOffersExchange() async {
        let p1 = bottle("p1", name: "Pavillon Rouge")
        let newcomer = bottle("n1", name: "Château Latour")
        let initial = MoveGrid(cellars: [bas], cellar: bas, rows: 3, cols: 4, slots: [GridSlot(row: 0, col: 0): p1], loose: [])
        let changed = MoveGrid(
            cellars: [bas], cellar: bas, rows: 3, cols: 4,
            slots: [GridSlot(row: 0, col: 0): p1, GridSlot(row: 2, col: 0): newcomer], loose: []
        )
        let reads = OSAllocatedUnfairLock(initialState: 0)
        let moves = OSAllocatedUnfairLock(initialState: 0)
        let client = BottleMoveClient(
            grid: { _ in
                let count = reads.withLock { value in value += 1; return value }
                return count == 1 ? initial : changed
            },
            move: { _, _ in moves.withLock { $0 += 1 } }
        )
        let vm = BottleMoveViewModel(
            purpose: .place(p1, from: MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            cellars: [bas], client: client, undoDelay: .milliseconds(10),
            sleep: { _ in try await Task.sleep(for: .milliseconds(2)) }
        )
        await vm.load()
        vm.tap(GridSlot(row: 2, col: 0))

        for _ in 0 ..< 50 where vm.taken == nil {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(vm.phase == .choosing)
        #expect(vm.taken?.traded == newcomer)
        #expect(vm.grid?.slots[GridSlot(row: 2, col: 0)] == newcomer)
        #expect(moves.withLock { $0 } == 0)

        // Accepting the offered exchange writes the swap.
        vm.exchange()
        for _ in 0 ..< 50 {
            if case .finished = vm.phase { break }
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(moves.withLock { $0 } == 1)
    }

    @Test func writeErrorRecoversWhenBottleAlreadyLandedOrRestoresGrid() async {
        struct Boom: Error {}
        let p1 = bottle("p1", name: "Pavillon Rouge")
        let target = GridSlot(row: 2, col: 0)
        let before = MoveGrid(cellars: [bas], cellar: bas, rows: 3, cols: 4, slots: [GridSlot(row: 0, col: 0): p1], loose: [])
        let after = MoveGrid(cellars: [bas], cellar: bas, rows: 3, cols: 4, slots: [target: p1], loose: [])

        // Case 1: response lost, reread confirms bottle arrived.
        let reads1 = OSAllocatedUnfairLock(initialState: 0)
        let vmRecovered = BottleMoveViewModel(
            purpose: .place(p1, from: MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            cellars: [bas],
            client: BottleMoveClient(
                grid: { _ in
                    let n = reads1.withLock { v in v += 1; return v }
                    return n <= 2 ? before : after
                },
                move: { _, _ in throw Boom() }
            ),
            undoDelay: .milliseconds(10),
            sleep: { _ in try await Task.sleep(for: .milliseconds(2)) }
        )
        await vmRecovered.load()
        vmRecovered.tap(target)
        for _ in 0 ..< 50 {
            if case .finished = vmRecovered.phase { break }
            try? await Task.sleep(for: .milliseconds(5))
        }
        if case .finished = vmRecovered.phase {} else { Issue.record("Expected recovery to finished") }

        // Case 2: move actually failed, grid reverts and error is presented.
        let vmFailed = BottleMoveViewModel(
            purpose: .place(p1, from: MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            cellars: [bas],
            client: BottleMoveClient(grid: { _ in before }, move: { _, _ in throw Boom() }),
            undoDelay: .milliseconds(10),
            sleep: { _ in try await Task.sleep(for: .milliseconds(2)) }
        )
        await vmFailed.load()
        vmFailed.tap(target)
        for _ in 0 ..< 50 where vmFailed.errors.message == nil {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(vmFailed.phase == .choosing)
        #expect(vmFailed.grid?.slots[GridSlot(row: 0, col: 0)] == p1)
        #expect(vmFailed.grid?.slots[target] == nil)
        #expect(vmFailed.errors.message != nil)
    }

    @Test func openCellarStartsOnGridAndAllowsStoringOrTakingOut() async {
        let p1 = bottle("p1", name: "Pavillon Rouge")
        let whisky = bottle("w1", name: "Lagavulin", type: .spirit, subtype: .whisky)
        let cellars = [bas, placard]
        let basGrid = MoveGrid(cellars: cellars, cellar: bas, rows: 3, cols: 4, slots: [GridSlot(row: 0, col: 0): p1], loose: [])
        let placardGrid = MoveGrid(cellars: cellars, cellar: placard, rows: 0, cols: 0, slots: [:], loose: [whisky])

        // Moving a bottle out of the cupboard opens on the grid cellar.
        let fromCupboard = BottleMoveViewModel(
            purpose: .place(whisky, from: MovePlace(cellarId: placard.id, slot: nil)),
            cellars: cellars, client: .serving([basGrid, placardGrid])
        )
        #expect(fromCupboard.cellarId == bas.id)

        // Storing a bottle from the grid into the cupboard inserts it at the front of loose.
        let toCupboard = BottleMoveViewModel(
            purpose: .place(p1, from: MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            cellars: cellars, client: .serving([basGrid, placardGrid]), undoDelay: .seconds(5)
        )
        await toCupboard.load()
        toCupboard.show(placard.id)
        await toCupboard.load()
        toCupboard.store()
        #expect(toCupboard.grid?.loose.first == p1)
        #expect(toCupboard.route.to == .init(cellar: .init(id: placard.id, name: "Placard"), slot: nil))

        // Filling a free slot from the cupboard removes the taken bottle and places it at target.
        let fillTarget = SlotTarget(cellarId: bas.id, cellarName: "Cave du bas", rowLabel: "C", colLabel: 1)
        let filler = BottleMoveViewModel(
            purpose: .fill(fillTarget), cellars: cellars, initialCellarId: placard.id,
            client: .serving([basGrid, placardGrid]), undoDelay: .seconds(5)
        )
        await filler.load()
        filler.take(whisky)
        #expect(filler.grid?.loose.isEmpty == true)
        #expect(filler.route.from == .init(cellar: .init(id: placard.id, name: "Placard"), slot: nil))
        #expect(filler.route.to == .init(cellar: .init(id: bas.id, name: "Cave du bas"), slot: .at("C01")))
    }

    @Test func loadFailureAndDeletedCellarFallback() async {
        struct Boom: Error {}
        let p1 = bottle("p1", name: "Pavillon Rouge")
        let failed = BottleMoveViewModel(
            purpose: .place(p1, from: MovePlace(cellarId: bas.id, slot: GridSlot(row: 0, col: 0))),
            cellars: [bas], client: BottleMoveClient(grid: { _ in throw Boom() }, move: { _, _ in })
        )
        await failed.load()
        #expect(failed.loadFailed)

        let deleted = BottleMoveViewModel(
            purpose: .place(p1, from: MovePlace(cellarId: garage.id, slot: GridSlot(row: 0, col: 0))),
            cellars: [bas, garage], client: BottleMoveClient(grid: { _ in nil }, move: { _, _ in })
        )
        #expect(deleted.cellarId == garage.id)
        await deleted.load()
        #expect(deleted.cellarId == nil)
    }
}
