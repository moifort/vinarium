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

    /// "A: Margaux, Bandol", a free slot as "+".
    private func found(_ tags: [CaveSearchTag] = [], _ text: String = "", in cellar: String? = "racks") -> [String] {
        let rails = rails(tags, text, in: cellar)
        func names(_ entries: [CellarPage.RailEntry]) -> String {
            entries.map { if case let .wine(item, _) = $0.content { item.title } else { "+" } }.joined(separator: ", ")
        }
        return (rails.rows + rails.kinds).map { "\($0.label): \(names($0.entries))" }
            + rails.cellars.map { "\($0.cellar.id): \(names($0.entries))" }
    }

    // MARK: Finding

    func testTagsOfOneFamilyAddUpAndFamiliesNarrowEachOther() {
        XCTAssertEqual(found([.drink(.red)]), ["A: Margaux, Bandol", "B: Margaux"])
        XCTAssertEqual(found([.drink(.red), .drink(.white)]), ["A: Margaux, Bandol", "B: Margaux, Chablis"])
        XCTAssertEqual(found([.drink(.red), .moment(.ready)]), ["A: Margaux", "B: Margaux"])
        XCTAssertEqual(found([.drink(.red), .moment(.ready), .place(row: "B", col: nil)]), ["B: Margaux"])
    }

    func testASparklingWineIsNotAmongTheWhites() {
        XCTAssertEqual(found([.drink(.white)]), ["B: Chablis"])
        XCTAssertEqual(found([.drink(.sparkling)]), ["B: Krug"])
    }

    func testMomentsFollowTheHomesRules() {
        XCTAssertEqual(found([.moment(.soon)]), ["B: Chablis"])
        XCTAssertEqual(found([.moment(.keep)]), ["A: Bandol"])
        let holds = CaveSearchTag.Moment.ready.holds
        XCTAssertFalse(holds(nil, nil, 2026))
        XCTAssertTrue(holds(2026, nil, 2026))
        XCTAssertFalse(holds(2020, 2025, 2026))
        XCTAssertTrue(CaveSearchTag.Moment.soon.holds(from: nil, until: 2027, year: 2026))
        XCTAssertFalse(CaveSearchTag.Moment.soon.holds(from: nil, until: 2028, year: 2026))
    }

    func testTextFindsTheWineItsKindAndItsCellar() {
        XCTAssertEqual(found([], "chateau MARG"), ["A: Margaux", "B: Margaux"])
        XCTAssertEqual(found([], "champ"), ["B: Krug"])
        XCTAssertEqual(found([.drink(.white)], "krug"), [])
        XCTAssertEqual(found([], "garage", in: nil), ["garage: Chablis"])
        XCTAssertEqual(found([], "rosso"), ["A: Margaux, Bandol", "B: Margaux"])
        XCTAssertEqual(found([], "ross"), [])
    }

    func testASlotIsReadHoweverItIsTyped() {
        for text in ["a2", "A02", "A 02", "a-2"] { XCTAssertEqual(found([], text), ["A: Bandol"], text) }
        XCTAssertEqual(found([], "a0"), ["A: Margaux, Bandol"])
        // A letter alone may still begin a name: nothing is hidden yet.
        XCTAssertEqual(rails([], "a").rows.count, 3)
        // No cellar has a row Z.
        XCTAssertEqual(found([], "z2"), [])
    }

    func testAFreeSlotShowsOnlyWhenItIsAllThatIsAsked() {
        XCTAssertEqual(found([.place(row: "A", col: 3)]), ["A: +"])
        XCTAssertEqual(found([.place(row: "A", col: 3)], in: nil), ["racks: +", "garage: +"])
        XCTAssertEqual(found([.place(row: "A", col: 3), .drink(.red)]), [])
        XCTAssertEqual(found([.place(row: "A", col: nil)]), ["A: Margaux, Bandol"])
        XCTAssertEqual(found([.place(row: "A", col: 9)]), [])
    }

    func testACellarWithoutSlotsAnswersToKindsNotToPlaces() {
        XCTAssertEqual(rails([.drink(.whisky)], in: "placard").kinds.map(\.label), [BeverageSubtype.whisky.label])
        XCTAssertEqual(rails([.drink(.spirit)], in: "placard").kinds.count, 4)
        XCTAssertTrue(rails([.place(row: "A", col: nil)], in: "placard").isEmpty)
        // There, "a1" is a word like any other.
        XCTAssertTrue(rails([], "a1", in: "placard").isEmpty)
        XCTAssertEqual(rails([.drink(.whisky), .drink(.white)], in: nil).cellars.map(\.id), ["racks", "garage", "placard"])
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
        XCTAssertEqual(model.rails.cellars.flatMap(\.entries).count, model.cards.first { $0.id == "bandol" }.map {
            Set($0.slots.map(\.cellarId)).count
        })
        XCTAssertEqual(model.cards.count, wines.count)
    }
}
