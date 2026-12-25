import XCTest
@testable import Vinarium

/// What the cave's search finds and offers, on two racks and a cupboard of spirits.
@MainActor
final class CaveSearchTests: XCTestCase {
    private static let racks = CellarSummary(id: "racks", name: "Cuisine", isPrimary: true, rows: 3, cols: 3, placedCount: 5)
    private static let garage = CellarSummary(id: "garage", name: "Garage", isPrimary: false, rows: 1, cols: 3, placedCount: 1)
    private static let year = 2026

    private static let cards: [CaveCuveeCard.Item] = [
        card("margaux", .red, from: 2020, until: 2035, [("racks", 0, 0), ("racks", 1, 0)]),
        card("bandol", .red, from: 2030, until: 2040, [("racks", 0, 1)]),
        card("chablis", .white, from: 2022, until: 2027, [("racks", 1, 1), ("garage", 0, 0)]),
        card("krug", .white, subtype: .sparkling, [("racks", 1, 2)]),
    ]
    private static let cupboard: [CaveCuveeCard.Item] = CaveCuveeCard.Item.cupboard

    private static func card(
        _ id: String, _ color: WineColor, subtype: BeverageSubtype? = nil, from: Int? = nil, until: Int? = nil,
        _ slots: [(String, Int, Int)]
    ) -> CaveCuveeCard.Item {
        .init(cuvee: CellarCuvee(
            key: id,
            wine: Wine(
                id: id, name: id.capitalized, color: color, subtype: subtype, domain: "Château \(id)",
                drinkFrom: from, drinkUntil: until, isInCellar: true, createdAt: .now, updatedAt: .now
            ),
            slots: slots.map { cellar, row, col in
                CuveeSlot(
                    beverageId: "\(id)-\(row)-\(col)", cellarId: cellar, row: row, col: col,
                    rowLabel: ["A", "B", "C"][row], colLabel: col + 1
                )
            }
        ), year: year)
    }

    private func rails(
        _ tags: [CaveSearchTag] = [], _ text: String = "", in cellar: String? = "racks"
    ) -> CellarPage.Rails {
        let all = Self.cards + Self.cupboard
        return .build(
            cards: all.compactMap { card in
                var card = card
                card.slots = card.slots.filter { cellar == nil || $0.cellarId == cellar }
                return card.slots.isEmpty ? nil : card
            },
            cellars: [Self.racks, Self.garage, .cupboard], selectedCellarId: cellar,
            freeOnly: false, knowsFreeSlots: true, search: CaveSearch(tags: tags, text: text), year: Self.year
        )
    }

    /// "Margaux racks A1 B1": the wine, then each cellar with its slots; a free slot is "+".
    private func found(_ tags: [CaveSearchTag] = [], _ text: String = "", in cellar: String? = "racks") -> [String] {
        let rails = rails(tags, text, in: cellar)
        XCTAssertTrue(rails.rows.isEmpty && rails.kinds.isEmpty && rails.cellars.isEmpty && rails.cases == nil)
        return (rails.results ?? []).map { found in
            let name = if case let .wine(item, _) = found.content { item.title } else { "+" }
            return ([name] + found.lines.flatMap { [$0.id] + $0.stock.positions }).joined(separator: " ")
        }
    }

    // MARK: Finding

    func testACardShowsThePriceOfTheBottleItOpens() {
        let bottles: [(cellar: String, row: Int, price: Double?)] = [("racks", 0, 250), ("racks", 1, 310), ("garage", 0, nil)]
        let slots = bottles.enumerated().map { index, bottle in
            CuveeSlot(
                beverageId: "b\(index)", cellarId: bottle.cellar, row: bottle.row, col: 0,
                rowLabel: ["A", "B"][bottle.row], colLabel: 1, price: bottle.price
            )
        }
        let margaux = Wine(
            id: "b0", name: "Margaux", purchasePrice: 250, isInCellar: true, createdAt: .now, updatedAt: .now
        )
        func opened(_ text: String) -> [String] {
            let rails = CellarPage.Rails.build(
                cards: [.init(cuvee: CellarCuvee(key: "margaux", wine: margaux, slots: slots), year: Self.year)],
                cellars: [Self.racks, Self.garage], selectedCellarId: nil,
                freeOnly: false, knowsFreeSlots: false, search: CaveSearch(text: text), year: Self.year
            )
            return (rails.results ?? []).map { found in
                guard case let .wine(item, bottleId) = found.content else { return "" }
                return "\(bottleId) \(item.price ?? "none")"
            }
        }
        XCTAssertEqual(opened("margaux"), ["b0 \(Money.formattedFromEur(250, fractionLength: 0))"])
        XCTAssertEqual(opened("b1"), ["b1 \(Money.formattedFromEur(310, fractionLength: 0))"])
        // The bottle found in the garage has no price: none is borrowed from the others.
        XCTAssertEqual(opened("garage"), ["b2 none"])
    }

    func testTagsOfOneFamilyAddUpAndFamiliesNarrowEachOther() {
        XCTAssertEqual(found([.drink(.red)]), ["Margaux racks A1 B1", "Bandol racks A2"])
        XCTAssertEqual(
            found([.drink(.red), .drink(.white)]),
            ["Margaux racks A1 B1", "Bandol racks A2", "Chablis racks B2"]
        )
        XCTAssertEqual(found([.drink(.red), .moment(.ready)]), ["Margaux racks A1 B1"])
        XCTAssertEqual(found([.drink(.red), .moment(.ready), .place(row: "B", col: nil)]), ["Margaux racks B1"])
    }

    func testASparklingWineIsNotAmongTheWhites() {
        XCTAssertEqual(found([.drink(.white)]), ["Chablis racks B2"])
        XCTAssertEqual(found([.drink(.sparkling)]), ["Krug racks B3"])
    }

    func testMomentsFollowTheHomesRules() {
        XCTAssertEqual(found([.moment(.soon)]), ["Chablis racks B2"])
        XCTAssertEqual(found([.moment(.keep)]), ["Bandol racks A2"])
        let holds = CaveSearchTag.Moment.ready.holds
        XCTAssertFalse(holds(nil, nil, 2026))
        XCTAssertTrue(holds(2026, nil, 2026))
        XCTAssertFalse(holds(2020, 2025, 2026))
        XCTAssertTrue(CaveSearchTag.Moment.soon.holds(from: nil, until: 2027, year: 2026))
        XCTAssertFalse(CaveSearchTag.Moment.soon.holds(from: nil, until: 2028, year: 2026))
    }

    func testTextFindsTheWineItsKindAndItsCellar() {
        XCTAssertEqual(found([], "chateau MARG"), ["Margaux racks A1 B1"])
        XCTAssertEqual(found([], "champ"), ["Krug racks B3"])
        XCTAssertEqual(found([.drink(.white)], "krug"), [])
        XCTAssertEqual(found([], "garage", in: nil), ["Chablis garage A1"])
        XCTAssertEqual(found([], "rosso"), ["Margaux racks A1 B1", "Bandol racks A2"])
        XCTAssertEqual(found([], "ross"), [])
    }

    func testASlotIsReadHoweverItIsTyped() {
        for text in ["a2", "A02", "A 02", "a-2"] { XCTAssertEqual(found([], text), ["Bandol racks A2"], text) }
        XCTAssertEqual(found([], "a0"), ["Margaux racks A1", "Bandol racks A2"])
        // A letter alone may still begin a name: nothing is hidden yet.
        XCTAssertEqual(rails([], "a").rows.count, 3)
        // No cellar has a row Z.
        XCTAssertEqual(found([], "z2"), [])
    }

    func testAFreeSlotShowsOnlyWhenItIsAllThatIsAsked() {
        XCTAssertEqual(found([.place(row: "A", col: 3)]), ["+ racks A3"])
        XCTAssertEqual(found([.place(row: "A", col: 3)], in: nil), ["+ racks A3", "+ garage A3"])
        XCTAssertEqual(found([.place(row: "A", col: 3), .drink(.red)]), [])
        XCTAssertEqual(found([.place(row: "A", col: nil)]), ["Margaux racks A1", "Bandol racks A2"])
        XCTAssertEqual(found([.place(row: "A", col: 9)]), [])
    }

    func testACellarWithoutSlotsAnswersToKindsNotToPlaces() {
        XCTAssertEqual(rails([.drink(.whisky)], in: "placard").results?.count, 3)
        XCTAssertEqual(rails([.drink(.spirit)], in: "placard").results?.count, Self.cupboard.count)
        XCTAssertTrue(rails([.place(row: "A", col: nil)], in: "placard").isEmpty)
        // There, "a1" is a word like any other.
        XCTAssertTrue(rails([], "a1", in: "placard").isEmpty)
        XCTAssertEqual(
            Array(found([.drink(.whisky), .drink(.white)], in: nil).prefix(2)),
            ["Chablis racks B2 garage A1", "Lagavulin 16 ans placard"]
        )
    }

    // MARK: Laying out

    func testAWineShowsEveryCellarOfItsOwnOnOneCard() throws {
        let found = CellarPage.Rails.build(
            cards: CaveCuveeCard.Item.previews, cellars: CellarSummary.previews, selectedCellarId: nil,
            freeOnly: false, knowsFreeSlots: true, search: CaveSearch(text: "pavillon")
        ).results
        let lines = try XCTUnwrap(found?.first?.lines)
        XCTAssertEqual(found?.count, 1)
        XCTAssertEqual(lines.map(\.id), ["bas", "garage", "large", "reserve"])
        XCTAssertEqual(lines[3].stock.positions, ["C08–10", "M63–64", "X92"])
        // Only the cellars drawn in zones unfold.
        XCTAssertEqual(lines.map { $0.reserve != nil }, [false, false, true, true])
        XCTAssertEqual(lines[3].reserve?.runs.map(\.count), [3, 2, 1])
    }

    func testAnUnfoldedCardTakesALineOfItsOwnAndLeavesNoHole() {
        let results = CellarPage.Rails.build(
            cards: Array(CaveCuveeCard.Item.previews.prefix(5)), cellars: CellarSummary.previews,
            selectedCellarId: "reserve", freeOnly: false, knowsFreeSlots: true,
            search: CaveSearch(tags: [.drink(.red), .drink(.white), .drink(.rosé), .drink(.sparkling)])
        ).results ?? []
        func layout(_ index: Int?) -> [Int] {
            CellarPage.FoundRow.rows(
                of: results, unfolded: index.map { .init(foundId: results[$0].id, cellarId: "reserve") }
            ).map { $0.reserve == nil ? $0.cards.count : 0 }
        }
        XCTAssertEqual(results.count, 5)
        XCTAssertEqual(layout(nil), [2, 2, 1])
        XCTAssertEqual(layout(0), [0, 2, 2])
        XCTAssertEqual(layout(1), [2, 0, 2])
        XCTAssertEqual(layout(4), [2, 2, 0])
        XCTAssertEqual(layout(3), [2, 2, 0])
    }

    func testTheWholeCellarIsDrawnHoweverLarge() {
        let slot = CellarStock.Slot(row: 9, col: 11, rowLabel: "J", colLabel: 12)
        let stock = CellarStock(id: "c", name: "Cellier", rows: 10, cols: 12, slots: [slot])
        XCTAssertEqual(stock.plan, .dots(rows: 10, cols: 12, lit: [119]))
    }

    // MARK: Editing

    func testASlotNarrowsItsRowAndARowWidensItsSlots() {
        var search = CaveSearch(tags: [.place(row: "A", col: nil), .drink(.red)], text: "a2")
        XCTAssertTrue(search.commitPlace(rows: 3))
        XCTAssertEqual(search, CaveSearch(tags: [.drink(.red), .place(row: "A", col: 2)]))
        search.add(.place(row: "A", col: 3))
        search.add(.place(row: "A", col: nil))
        XCTAssertEqual(search.tags, [.drink(.red), .place(row: "A", col: nil)])
    }

    func testAWordNeverBecomesATagByItself() {
        for text in ["rouge", "a", "a0", "z2"] {
            var search = CaveSearch(text: text)
            XCTAssertFalse(search.commitPlace(rows: 3), text)
            XCTAssertEqual(search, CaveSearch(text: text))
        }
    }

    func testReplacingATagKeepsItsPlaceAndNoDouble() {
        var search = CaveSearch(tags: [.drink(.red), .drink(.white), .moment(.ready)])
        search.replace(.moment(.ready), with: .moment(.keep))
        XCTAssertEqual(search.tags, [.drink(.red), .drink(.white), .moment(.keep)])
        search.replace(.drink(.red), with: .drink(.white))
        XCTAssertEqual(search.tags, [.drink(.white), .moment(.keep)])
    }

    // MARK: Offering

    func testOnlyTagsThatFindSomethingAreOffered() {
        XCTAssertEqual(rails().offer.lines, [
            [.drink(.red), .drink(.white), .drink(.sparkling)],
            [.moment(.ready), .moment(.soon), .moment(.keep)],
            [.place(row: "A", col: nil), .place(row: "B", col: nil)],
        ])
        // Every red to keep is on row A: neither "Rouge" nor "A" would narrow it further.
        XCTAssertEqual(rails([.moment(.keep)]).offer.lines, [[.moment(.ready), .moment(.soon)]])
    }

    func testRowsAreOfferedInOneCellarOnly() {
        XCTAssertFalse(rails(in: nil).offer.lines.joined().contains { $0.family == .place })
        XCTAssertFalse(rails(in: "placard").offer.lines.joined().contains { $0.family != .drink })
        XCTAssertTrue(rails(in: "placard").offer.lines[0].contains(.drink(.spirit)))
    }

    func testTypingOffersTheTagMeant() {
        XCTAssertEqual(rails([], "rou").offer.lines, [[.drink(.red)]])
        XCTAssertEqual(rails([], "boi").offer.lines, [[.moment(.ready), .moment(.soon)]])
        XCTAssertEqual(rails([], "r").offer.lines, [])
        XCTAssertEqual(rails([], "a").offer.lines, [[.place(row: "A", col: nil), .place(row: "A", col: 1), .place(row: "A", col: 2)]])
        XCTAssertEqual(rails([.drink(.white)], "b0").offer.lines, [[.place(row: "B", col: 2)]])
    }

    func testATagsMenuHoldsWhatItCanBecome() {
        let offer = rails([.drink(.red), .place(row: "A", col: nil)]).offer
        // Row A has no white.
        XCTAssertEqual(offer.alternatives[.drink(.red)], [.drink(.red)])
        XCTAssertEqual(offer.alternatives[.place(row: "A", col: nil)], [.place(row: "A", col: nil), .place(row: "B", col: nil)])
    }

    // MARK: Loading

    /// A bottle on a page not read yet would be missing from what is found.
    func testASearchReadsTheRestOfTheCave() async {
        let wines = CellarCuvee.previews
        let model = CellarGridViewModel(
            preview: CellarSnapshot(cuvees: Array(wines.prefix(1)), cellars: CellarSummary.previews),
            fetchPage: { _, after, _ in
                XCTAssertEqual(after, wines[0].key)
                return CuveesPage(cuvees: Array(wines.dropFirst()), hasMore: false)
            }
        )
        await model.load { _, _ in
            CellarOverview(cellars: CellarSummary.previews, cuvees: CuveesPage(cuvees: Array(wines.prefix(1)), hasMore: true))
        }
        await model.startSearch()
        XCTAssertEqual(model.cuvees.count, wines.count)
        model.search.text = "bandol"
        XCTAssertEqual(model.rails.results?.first?.lines.count, model.cards.first { $0.id == "bandol" }.map {
            Set($0.slots.map(\.cellarId)).count
        })
        XCTAssertEqual(model.cards.count, wines.count)
    }
}
