import XCTest
@testable import Vinarium

@MainActor
final class JournalTests: XCTestCase {
    private func movement(
        _ id: String, actor: String = "alice", name: String = "Les Charmes", producer: String = "Domaine",
        vintage: Int = 2020, type: BeverageType = .wine, place: BottlePlace = .slot("A1"),
        entered: Bool = false, seconds: TimeInterval = 43_200, cellarID: String? = "bas", cellarName: String? = "Cave du bas"
    ) -> JournalMovement {
        JournalMovement(
            wine: .init(
                type: entered ? "in" : "out", date: Date(timeIntervalSince1970: seconds), wineId: id,
                wineName: name, wineBeverageType: type, wineSubtype: nil, wineColor: .white, wineVintage: vintage,
                place: place, rating: nil, memberName: nil, producer: producer
            ),
            actorID: actor, cellarID: cellarID, cellarName: cellarName
        )
    }

    private func page(_ events: [JournalMovement], next: String? = nil) -> HistoryPage {
        HistoryPage(events: events, hasMore: next != nil, endCursor: next)
    }

    func testAHousematesMoveCarriesTheirInitialAndYourOwnDoesNot() {
        let mine = movement("a").wine
        XCTAssertNil(mine.activityItem(index: 0).memberName)
        let theirs = HistoryPage.sample.events.compactMap(\.wine.memberName)
        XCTAssertTrue(theirs.contains("Camille"))
        XCTAssertEqual(
            HistoryPage.sample.events.compactMap { $0.wine.activityItem(index: 0).memberName }, theirs
        )
        XCTAssertEqual(MemberInitial.letter(of: " élodie Martin"), "É")
        XCTAssertNil(MemberInitial.letter(of: "  "))
        XCTAssertNotEqual(MemberInitial.slot(of: "Camille"), MemberInitial.slot(of: "Louise"))
    }

    func testGroupsDifferentBottlesByCuveeAndRetainsEachPositionAndTime() throws {
        let moves = [
            movement("a", name: " LÉS  Charmes", producer: "DOMAINE", place: .slot("C3")),
            movement("b", place: .slot("C4"), seconds: 42_000),
            movement("c", entered: true), movement("d", entered: true),
        ]
        let day = try XCTUnwrap(JournalDay.group(moves).first)
        XCTAssertEqual(day.rows.count, 3)
        let row = try XCTUnwrap(day.rows.first)
        XCTAssertEqual(row.bottles.map(\.wineId), ["a", "b"])
        XCTAssertEqual(row.bottles.map(\.date), moves.prefix(2).map(\.wine.date))
        XCTAssertEqual(row.slots, [.slot("C3"), .slot("C4")])
    }

    func testOnlyMatchingExitsInTheSameKnownCellarAndLocalDayAreCombined() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 3600)!
        let moves = [
            movement("late", seconds: 83_000), movement("a"), movement("b", actor: "bob"),
            movement("c", producer: "Another"), movement("d", name: "Charmes"),
            movement("e", vintage: 2019), movement("f", type: .spirit),
            movement("g", place: .cellar("Placard"), cellarID: "p", cellarName: "Placard"),
            movement("h", place: .cellar("Cuisine"), cellarID: "k", cellarName: "Cuisine"),
            movement("i", place: .cellar("Placard"), cellarID: "p", cellarName: "Placard"),
        ]
        let days = JournalDay.group(moves, calendar: calendar)
        XCTAssertEqual(days.map { $0.rows.count }, [1, 8])
        XCTAssertEqual(days.last?.rows.first(where: { $0.cellar == "Placard" })?.bottles.count, 2)
    }

    func testUnknownGridNeverGetsACellarNameOrCombinesTwoExits() {
        let moves = [
            movement("a", cellarID: nil, cellarName: nil),
            movement("b", place: .slot("C4"), cellarID: nil, cellarName: nil),
        ]
        let rows = JournalDay.group(moves).flatMap(\.rows)
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.allSatisfy { $0.cellar == nil })
    }

    func testUnnamedSlotlessCellarKeepsItsDefaultLabel() {
        let place = BottlePlace.journal("", hasSlot: false, cellarName: nil)
        let movement = movement("a", place: place, cellarID: "one", cellarName: nil)
        XCTAssertEqual(JournalDay.group([movement]).first?.rows.first?.cellar, place.text)
    }

    func testASlotOfTheUnnamedPrimaryCellarKeepsItsDefaultLabel() {
        let row = JournalDay.group([movement("a", cellarID: "one", cellarName: nil)]).first?.rows.first
        XCTAssertEqual(row?.cellar, CellarSummary(id: "one", name: nil, isPrimary: true).displayName)
        XCTAssertEqual(row?.slots, [.slot("A1")])
    }

    func testSameNameAndSlotDoNotMergeGridsButARenameKeepsTheSameIdentity() {
        let rows = JournalDay.group([
            movement("a", cellarID: "one", cellarName: "Garage"),
            movement("b", cellarID: "two", cellarName: "Garage"),
            movement("c", cellarID: "one", cellarName: "Réserve"),
        ]).flatMap(\.rows)
        XCTAssertEqual(rows.map { $0.bottles.map(\.wineId) }, [["a", "c"], ["b"]])
    }

    func testPaletteIsStableAcrossOrderAndRenamesAndResolvesNameOnlyBadges() {
        let palette = CellarTagPalette(cache: SnapshotCache(UUID().uuidString, version: 1))
        defer { palette.clear() }
        let cellars = CellarSummary.previews + [.cupboard]
        let colors = cellars.map { palette.color(for: $0.id, name: $0.displayName, cellars: cellars) }
        XCTAssertEqual(Set(colors).count, cellars.count)
        for (index, cellar) in cellars.enumerated() {
            XCTAssertEqual(colors[index], palette.color(for: cellar.id, name: "Renamed", cellars: cellars.reversed()))
            XCTAssertEqual(colors[index], palette.color(for: nil, name: cellar.displayName, cellars: cellars))
        }
    }

    func testAColorCollisionCannotReassignAnExistingCellarAcrossColdStarts() {
        let cache = SnapshotCache<[String: Int]>(UUID().uuidString, version: 1)
        defer { cache.remove() }
        let b = CellarSummary(id: "b", name: "Garage", isPrimary: false)
        let d = CellarSummary(id: "d", name: "Placard", isPrimary: false)
        func coldColor(_ cellar: CellarSummary, _ active: [CellarSummary]) -> UInt32 {
            CellarTagPalette(cache: cache).color(for: cellar.id, name: cellar.displayName, cellars: active)
        }
        let first = coldColor(d, [d])
        let second = coldColor(b, [b, d])
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(first, coldColor(d, [b, d]))
        XCTAssertEqual(second, coldColor(b, [b]))
        XCTAssertEqual(second, coldColor(b, [b, d]))
        XCTAssertEqual(first, coldColor(d, [b, d]))
    }

    func testOnlyMissingCellarIDTriggersLegacyPaging() async {
        let message = #"Cannot query field "cellarId" on type "JournalEvent". Did you mean "cellarName"?"#
        let code = "GRAPHQL_VALIDATION_FAILED"
        let errors = [["message": message, "extensions": ["code": code]] as [String: Any]]
        let body = try? JSONSerialization.data(withJSONObject: ["errors": errors])
        XCTAssertTrue(CellarAPI.missingJournalCellarID(in: body ?? Data()))
        XCTAssertFalse(CellarAPI.missingJournalCellarID(APIError.domain(code: "FORBIDDEN", messages: [message])))
        XCTAssertFalse(CellarAPI.missingJournalCellarID(APIError.domain(code: code, messages: ["Unknown field"])))
        var requests = 0
        let model = JournalViewModel(fetch: { _, _ in
            requests += 1
            throw APIError.domain(code: code, messages: [message])
        }, legacy: { _, cursor in
            self.page([self.movement(cursor ?? "a", cellarID: nil, cellarName: nil)], next: cursor == nil ? "b" : nil)
        })
        await model.reload()
        await model.more()
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(model.days.first?.rows.count, 2)
    }

    func testEmptyPageAndDaySplitOverTwoMorePages() async {
        let model = JournalViewModel { _, cursor in
            switch cursor {
            case nil: self.page([], next: "empty")
            case "empty": self.page([self.movement("a")], next: "partial")
            default: self.page([self.movement("b"), self.movement("entry", entered: true)])
            }
        }
        await model.reload()
        XCTAssertTrue(model.loaded)
        XCTAssertEqual(model.cursor, "empty")
        await model.more()
        XCTAssertTrue(model.days.isEmpty)
        await model.more()
        XCTAssertEqual(model.visibleDays(.exits).first?.rows.first?.bottles.count, 2)
        XCTAssertEqual(model.visibleDays(.entries).first?.rows.count, 1)
        XCTAssertNil(model.cursor)
    }

    func testPageFailureKeepsEarlierDaysAndRetryResumesAtCursor() async {
        var fail = true
        let model = JournalViewModel { _, cursor in
            if cursor == nil { return self.page([self.movement("a", seconds: 140_000), self.movement("b")], next: "b") }
            if fail {
                fail = false
                throw URLError(.notConnectedToInternet)
            }
            return self.page([self.movement("c", entered: true)])
        }
        await model.reload()
        await model.more()
        XCTAssertTrue(model.failed)
        XCTAssertEqual(model.days.count, 1)
        XCTAssertEqual(model.cursor, "b")
        await model.retry()
        XCTAssertFalse(model.failed)
        XCTAssertEqual(model.days.count, 2)
        XCTAssertEqual(model.visibleDays(.entries).first?.rows.first?.wine.wineId, "c")
    }

    func testDeletedCursorDoesNotDuplicateMovements() async {
        var requests = 0
        let model = JournalViewModel { _, cursor in
            requests += 1
            if requests == 3 {
                XCTAssertNil(cursor)
                return self.page([self.movement("a")])
            }
            return self.page([self.movement("a")], next: requests == 1 ? "before" : "after")
        }
        await model.reload()
        await model.more()
        XCTAssertTrue(model.failed)
        await model.retry()
        XCTAssertEqual(model.days.first?.rows.first?.bottles.count, 1)
    }
}
