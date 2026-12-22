import XCTest
@testable import Vinarium

@MainActor
final class JournalTests: XCTestCase {
    private func movement(
        _ id: String, actor: String = "alice", name: String = "Les Charmes", producer: String = "Domaine",
        vintage: Int = 2020, type: BeverageType = .wine, place: BottlePlace = .slot("A1"),
        entered: Bool = false, seconds: TimeInterval = 43_200
    ) -> JournalMovement {
        JournalMovement(
            wine: .init(
                type: entered ? "in" : "out", date: Date(timeIntervalSince1970: seconds), wineId: id,
                wineName: name, wineBeverageType: type, wineSubtype: nil, wineColor: .white, wineVintage: vintage,
                place: place, rating: nil, memberName: nil, producer: producer
            ),
            actorID: actor
        )
    }

    private func page(_ events: [JournalMovement], next: String? = nil) -> HistoryPage {
        HistoryPage(events: events, cellars: .some(CellarSummary.withCupboard), hasMore: next != nil, endCursor: next)
    }

    func testGroupsDifferentBottlesByCuveeAndRetainsEachPositionAndTime() throws {
        let moves = [
            movement("a", name: " LÉS  Charmes", producer: "DOMAINE", place: .slot("C3")),
            movement("b", place: .slot("C4"), seconds: 42_000),
            movement("c", entered: true), movement("d", entered: true),
        ]
        let day = try XCTUnwrap(JournalDay.group(moves, cellars: CellarSummary.withCupboard).first)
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
            movement("g", place: .cellar("Placard")), movement("h", place: .cellar("Cuisine")),
            movement("i", place: .cellar("Placard")),
        ]
        let days = JournalDay.group(moves, cellars: CellarSummary.withCupboard, calendar: calendar)
        XCTAssertEqual(days.map { $0.rows.count }, [1, 8])
        XCTAssertEqual(days.last?.rows.first(where: { $0.cellar == "Placard" })?.bottles.count, 2)
    }

    func testUnknownGridNeverGetsACellarNameOrCombinesTwoExits() {
        let moves = [movement("a"), movement("b", place: .slot("C4"))]
        for cellars in [CellarSummary.previews, []] {
            let rows = JournalDay.group(moves, cellars: cellars).flatMap(\.rows)
            XCTAssertEqual(rows.count, 2)
            XCTAssertTrue(rows.allSatisfy { $0.cellar == nil })
        }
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
