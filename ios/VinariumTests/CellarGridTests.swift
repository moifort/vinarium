import XCTest
@testable import Vinarium

@MainActor
final class CellarGridTests: XCTestCase {
    /// The server orders by name and the rails by slot: a partial page would open the
    /// cave on some of its bottles, then reorder every rail once the rest arrived.
    func testEveryCellarIsReadWholeAtOnce() async {
        let wines = (0 ..< 45).map { Self.cuvee($0) }
        let model = CellarGridViewModel(
            preview: CellarSnapshot(cuvees: [], cellars: CellarSummary.withCupboard),
            fetchPage: { _, _, _ in
                XCTFail("The cave asked for a second page")
                return CuveesPage(cuvees: [], hasMore: false)
            }
        )
        XCTAssertNil(model.selectedCellarId)

        await model.load { limit, _ in
            CellarOverview(
                cellars: CellarSummary.withCupboard,
                cuvees: CuveesPage(cuvees: Array(wines.prefix(limit)), hasMore: limit < wines.count)
            )
        }

        XCTAssertEqual(model.cuvees.count, wines.count)
        XCTAssertFalse(model.cuveesHasMore)
    }

    // MARK: - Free slots

    private static let racks = CellarSummary(id: "racks", name: "Cuisine", isPrimary: true, rows: 2, cols: 3, placedCount: 2)
    private static let full = CellarSummary(id: "full", name: "Garage", isPrimary: false, rows: 1, cols: 1, placedCount: 1)
    private static let empty = CellarSummary(id: "empty", name: "Neuve", isPrimary: false, rows: 1, cols: 2)
    private static let filled = [("racks", 0, 0), ("racks", 1, 1), ("full", 0, 0)]

    private func rails(
        _ cellars: [CellarSummary], selected: String? = nil, freeOnly: Bool, knows: Bool = true,
        filled: [(String, Int, Int)] = CellarGridTests.filled
    ) -> CellarPage.Rails {
        let cards = filled.enumerated()
            .filter { selected == nil || $0.element.0 == selected }
            .map { index, slot in
                let bottle = CuveeSlot(
                    beverageId: "wine-\(index)", cellarId: slot.0, row: slot.1, col: slot.2,
                    rowLabel: ["A", "B"][slot.1], colLabel: slot.2 + 1
                )
                return CaveCuveeCard.Item(cuvee: Self.cuvee(index, slots: [bottle]))
            }
        return .build(
            cards: cards, cellars: cellars, selectedCellarId: selected, freeOnly: freeOnly, knowsFreeSlots: knows
        )
    }

    func testCardPriceHasNoCentsAndIsAbsentWithoutOne() {
        func price(_ euros: Double?) -> String? {
            var wine = CellarCuvee.previews[0].wine
            wine.purchasePrice = euros
            return CaveCuveeCard.Item(cuvee: CellarCuvee(key: "w", wine: wine, slots: [])).price
        }
        XCTAssertEqual(price(1250.4), Money.formattedFromEur(1250.4, fractionLength: 0))
        XCTAssertNil(price(nil))
        XCTAssertNil(price(0))
    }

    func testFreeOnlyKeepsEachRowWithItsFreeSlots() {
        let all = rails([Self.racks, Self.full], selected: "racks", freeOnly: false)
        XCTAssertEqual(all.rows.map(\.entries.count), [3, 3])
        let free = rails([Self.racks, Self.full], selected: "racks", freeOnly: true)
        XCTAssertEqual(free.freeSlots, .count(4))
        XCTAssertEqual(free.rows.map(\.label), ["A", "B"])
        XCTAssertEqual(free.rows.map { $0.entries.compactMap(\.position) }, [["02", "03"], ["01", "03"]])
    }

    func testAcrossCellarsFreeSlotsAddUpAndEachCellarSaysWhyItHasNone() {
        let free = rails([Self.racks, Self.full, .cupboard, Self.empty], freeOnly: true)
        XCTAssertEqual(free.freeSlots, .count(6))
        XCTAssertEqual(free.cellars.map(\.note), [nil, .full, .slotless, nil])
        XCTAssertEqual(free.cellars[0].entries.compactMap(\.position), ["A02–03", "B01", "B03"])
    }

    func testAFullCellarKeepsItsBottlesWhenOnlyFreeSlotsAreAsked() {
        let shown = rails([Self.racks, Self.full], selected: "full", freeOnly: true)
        XCTAssertEqual(shown.freeSlots, .full)
        XCTAssertEqual(shown.rows.first?.entries.count, 1)
    }

    func testNothingIsCountedInAnEmptyCellarNorInOneWithoutSlots() {
        XCTAssertEqual(rails([Self.empty], freeOnly: false, filled: []).freeSlots, .uncounted)
        XCTAssertEqual(rails([.cupboard, Self.racks], selected: "placard", freeOnly: true).freeSlots, .uncounted)
    }

    func testTheServersCountStandsInUntilEveryBottleIsKnown() {
        let partial = rails([Self.racks, Self.full], freeOnly: true, knows: false, filled: [("racks", 0, 0)])
        XCTAssertEqual(partial.freeSlots, .count(4))
        XCTAssertTrue(partial.cellars.isEmpty)
    }

    func testAWideCellarGathersNeighbouringFreeSlots() {
        let wide = CellarSummary(id: "wide", name: "Large", isPrimary: true, rows: 1, cols: 16)
        let free = rails([wide], freeOnly: true, filled: [("wide", 0, 3)])
        XCTAssertEqual(free.freeSlots, .count(15))
        XCTAssertEqual(free.rows.first?.entries.map(\.position), ["01–03", "05–16"])
    }

    func testEachCardShowsThePriceOfItsOwnBottle() {
        let wide = CellarSummary(id: "wide", name: "Large", isPrimary: true, rows: 1, cols: 16)
        func prices(in cellar: CellarSummary, _ euros: [Double?]) -> [String] {
            let slots = euros.enumerated().map { index, price in
                CuveeSlot(
                    beverageId: "b\(index)", cellarId: cellar.id, row: 0, col: index,
                    rowLabel: "A", colLabel: index + 1, price: price
                )
            }
            let rails = CellarPage.Rails.build(
                cards: [.init(cuvee: Self.cuvee(0, slots: slots))], cellars: [cellar],
                selectedCellarId: cellar.id, freeOnly: false, knowsFreeSlots: false
            )
            return rails.rows.flatMap(\.entries).map { entry in
                guard case let .wine(item, bottleId) = entry.content else { return "" }
                return "\(entry.position ?? "") \(bottleId) \(item.price ?? "none")"
            }
        }
        let low = Money.formattedFromEur(32, fractionLength: 0), high = Money.formattedFromEur(45, fractionLength: 0)
        XCTAssertEqual(prices(in: Self.racks, [32, 45, nil]), ["01 b0 \(low)", "02 b1 \(high)", "03 b2 none"])
        // Neighbours share a card only at the same price.
        XCTAssertEqual(prices(in: wide, [32, 32, 45, 32]), ["01–02 b0 \(low)", "03 b2 \(high)", "04 b3 \(low)"])
    }

    func testABottleBesideTheFirstLeavesTheCellarAndOpensAsItself() {
        let prices: [Double?] = [250, 310, nil]
        let bottles = prices.enumerated().map { col, price in
            CuveeSlot(
                beverageId: "b\(col)", cellarId: "racks", row: 0, col: col,
                rowLabel: "A", colLabel: col + 1, price: price
            )
        }
        let cuvee = Self.cuvee(0, slots: bottles)
        let model = CellarGridViewModel(preview: CellarSnapshot(cuvees: [cuvee], cellars: [Self.racks]))

        XCTAssertEqual(bottles.map { model.rowItem(for: $0.beverageId)?.id }, ["b0", "b1", "b2"])
        XCTAssertEqual(model.rowItem(for: "b1")?.position, "A2")
        XCTAssertNil(model.rowItem(for: "gone"))
        XCTAssertEqual(model.preview(for: "b1")?.purchasePrice, 310)
        XCTAssertNil(model.preview(for: "b2")?.purchasePrice)
    }

    func testEachBottleHasItsCardAtItsSlotWithoutASearch() {
        func shown(_ cellarId: String?, _ search: CaveSearch = CaveSearch()) -> CellarPage.Rails {
            .build(
                cards: CaveCuveeCard.Item.previews.filter { $0.id == "pavillon" }, cellars: CellarSummary.previews,
                selectedCellarId: cellarId, freeOnly: false, knowsFreeSlots: false, search: search
            )
        }
        func bottles(_ entries: [CellarPage.RailEntry]) -> [String] {
            entries.map { entry in
                guard case let .wine(_, bottleId) = entry.content else { return "" }
                return "\(entry.position ?? "") \(bottleId)"
            }
        }
        XCTAssertEqual(
            shown("bas").rows.map { bottles($0.entries) }, [["01 pavillon-1", "05 pavillon-2"], ["02 pavillon-3"]]
        )
        // Past twelve rows or columns, neighbours of the same wine share a card.
        XCTAssertEqual(shown("large").rows.map { bottles($0.entries) }, [["01–03 pavillon-5"]])
        let all = Dictionary(uniqueKeysWithValues: shown(nil).cellars.map { ($0.id, bottles($0.entries)) })
        XCTAssertEqual(all["bas"], ["A01 pavillon-1", "A05 pavillon-2", "B02 pavillon-3"])
        XCTAssertEqual(all["reserve"], ["C08–10 pavillon-8", "M63–64 pavillon-11", "X92 pavillon-13"])
        // A search gathers them all.
        XCTAssertEqual(shown("bas", CaveSearch(text: "pavillon")).results?.map { $0.lines.map(\.slots.count) }, [[3]])
    }

    func testWineCasesStandOnTheirOwnRailAndLeaveTheSlotsFree() {
        func shown(_ search: CaveSearch = CaveSearch(), freeOnly: Bool = false) -> CellarPage.Rails {
            .build(
                cards: CaveCuveeCard.Item.withCases, cellars: [CellarSummary.previews[0]], selectedCellarId: nil,
                freeOnly: freeOnly, knowsFreeSlots: true, search: search
            )
        }
        let all = shown()
        XCTAssertEqual(all.cases?.entries.compactMap(\.count).sorted(), [6, 11])
        XCTAssertEqual(all.cases?.entries.map(\.isCase), [true, true])
        XCTAssertFalse(all.rows.flatMap(\.entries).contains { $0.isCase })
        // A case takes no slot, whatever the row and column it carries.
        let slotted = CellarCuvee.withCases.flatMap(\.slots).filter(\.hasSlot).count
        XCTAssertEqual(all.freeSlots, .count(30 - slotted))
        XCTAssertNil(shown(freeOnly: true).cases)
        // Found, a wine's case and its slots share a line.
        let found = shown(CaveSearch(text: "tempier")).results
        XCTAssertEqual(found?.map { $0.lines.map(\.cased) }, [[11]])
        XCTAssertEqual(found?.first?.lines.first?.stock.positions, ["B1"])
        XCTAssertNil(rails([Self.racks], freeOnly: false, filled: [("racks", 0, 0)]).cases)
    }

    func testAcrossCellarsOnlyAGridShowsItsSlotlessBottlesAsCases() {
        let rails = CellarPage.Rails.build(
            cards: CaveCuveeCard.Item.withCases + CaveCuveeCard.Item.cupboard,
            cellars: [CellarSummary.previews[0], .cupboard], selectedCellarId: nil, freeOnly: false,
            knowsFreeSlots: true
        )
        XCTAssertEqual(rails.cellars.map { $0.entries.filter(\.isCase).count }, [2, 0])
    }

    /// Hiding the bottles needs them all, or a slot not loaded yet would pass for free.
    func testFreeOnlyAcrossCellarsLoadsTheRestFirst() async throws {
        let wines = (0 ..< 3).map { Self.cuvee($0) }
        let model = CellarGridViewModel(
            preview: CellarSnapshot(cuvees: [], cellars: [Self.racks, Self.full]),
            fetchPage: { _, after, _ in
                XCTAssertEqual(after, "wine-0")
                return CuveesPage(cuvees: Array(wines.dropFirst()), hasMore: false)
            }
        )
        await model.load { _, _ in
            CellarOverview(cellars: [Self.racks, Self.full], cuvees: CuveesPage(cuvees: [wines[0]], hasMore: true))
        }
        XCTAssertFalse(model.knowsFreeSlots)
        model.freeOnly = true
        for _ in 0 ..< 100 where !model.knowsFreeSlots { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(model.knowsFreeSlots)
        XCTAssertEqual(model.cuvees.count, 3)
    }

    /// The home's tile picks the cellar and checks the free slots; the visit loads once.
    func testTheHomeOpensTheCaveOnACellarsFreeSlots() async throws {
        let model = CellarGridViewModel(
            preview: CellarSnapshot(cuvees: [Self.cuvee(0)], cellars: [Self.racks, Self.full]),
            fetchPage: { _, _, _ in
                XCTFail("the visit of the tab loads, not the opening")
                return CuveesPage(cuvees: [], hasMore: false)
            }
        )
        model.search = CaveSearch(text: "margaux")
        model.open(CaveOpening(cellarId: Self.racks.id, freeOnly: true))
        XCTAssertEqual(model.selectedCellarId, Self.racks.id)
        XCTAssertTrue(model.freeOnly)
        XCTAssertFalse(model.search.isActive)
        try await Task.sleep(for: .milliseconds(50))
        let placed = Self.cuvee(1, slots: [
            CuveeSlot(beverageId: "wine-1", cellarId: Self.racks.id, row: 0, col: 0, rowLabel: "A", colLabel: 1),
        ])
        await model.load { _, cellarId in
            XCTAssertEqual(cellarId, Self.racks.id)
            return CellarOverview(
                cellars: [Self.racks, Self.full], cuvees: CuveesPage(cuvees: [placed], hasMore: false)
            )
        }
        XCTAssertEqual(model.rails.freeSlots, .count(5))
        XCTAssertEqual(model.rails, CellarPage.Rails.build(
            cards: model.cards, cellars: model.cellars, selectedCellarId: Self.racks.id,
            freeOnly: true, knowsFreeSlots: true
        ))

        model.open(CaveOpening())
        XCTAssertNil(model.selectedCellarId)
        XCTAssertFalse(model.freeOnly)
    }

    /// The same cellar again, larger than a page: the filter leaves the rest to the visit.
    func testReopeningTheSameCellarFetchesNothingItself() async throws {
        let model = CellarGridViewModel(
            preview: CellarSnapshot(cuvees: [], cellars: [Self.racks, Self.full]),
            fetchPage: { _, _, _ in
                XCTFail("the visit of the tab loads, not the opening")
                return CuveesPage(cuvees: [], hasMore: false)
            }
        )
        await model.load { _, _ in
            CellarOverview(
                cellars: [Self.racks, Self.full], cuvees: CuveesPage(cuvees: [Self.cuvee(0)], hasMore: true)
            )
        }
        model.open(CaveOpening(freeOnly: true))
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertTrue(model.freeOnly)
    }

    func testTheHomeTileChecksTheFreeSlotsOnlyBesideABottle() {
        func opening(_ occupied: Int, of capacity: Int, isOpen: Bool = false) -> CaveOpening {
            let inventory = DashboardCellar.Inventory(capacity: capacity, occupied: occupied)
            let cellar = DashboardCellar(id: "a", name: nil, isOpen: isOpen, inventory: inventory)
            return DashboardCellar.caveOpening(selected: cellar, inventory: inventory)
        }
        XCTAssertEqual(opening(5, of: 12), CaveOpening(cellarId: "a", freeOnly: true))
        XCTAssertEqual(opening(12, of: 12), CaveOpening(cellarId: "a"))
        XCTAssertEqual(opening(0, of: 12), CaveOpening(cellarId: "a"))
        XCTAssertEqual(opening(0, of: 0, isOpen: true), CaveOpening(cellarId: "a"))
        let all = DashboardCellar.Inventory(capacity: 12, occupied: 5)
        XCTAssertEqual(DashboardCellar.caveOpening(selected: nil, inventory: all), CaveOpening(freeOnly: true))
    }

    private static func cuvee(_ index: Int, slots: [CuveeSlot] = []) -> CellarCuvee {
        let id = "wine-\(index)"
        return CellarCuvee(
            key: id,
            wine: Wine(id: id, name: id, isInCellar: true, createdAt: .now, updatedAt: .now),
            slots: slots
        )
    }
}
