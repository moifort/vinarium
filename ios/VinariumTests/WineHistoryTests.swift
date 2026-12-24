import XCTest
@testable import Vinarium

/// The drinking window closes the history of every bottle, in the cellar or out of it.
@MainActor
final class WineHistoryTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_798_070_400) // 24 December 2026
    private var lastMonth: Date { now.addingTimeInterval(-30 * 86_400) }

    private func steps(
        from: Int? = 2014, until: Int? = 2040, bought: Bool = true, cellar: CellarInfo? = nil,
        tasted: Bool = false, gift: GiftInfo? = nil, moves: [CellarMove] = []
    ) -> [WineTimeline.Step] {
        WineDetailView.timeline(UserWineDetail(
            id: "wine", name: "Lafaurie", color: .white, domain: nil, vintage: 2009,
            appellation: nil, region: nil, country: nil, grapeVarieties: [], alcoholContent: nil,
            classification: nil, purchasePrice: nil, purchaseDate: bought ? "2026-11-20" : nil,
            drinkFrom: from, drinkUntil: until, notes: nil, giftedBy: nil,
            createdAt: lastMonth, updatedAt: now, cellar: cellar,
            consumption: tasted ? ConsumptionInfo(
                consumedDate: now, rating: 3, tastingNotes: nil, contacts: nil, favorite: nil
            ) : nil,
            gift: gift, recommendation: nil, moves: moves
        ), now: now)
    }

    func testATastedBottleClosesOnItsYears() throws {
        let steps = steps(tasted: true)
        XCTAssertEqual(steps.map(\.id), ["acquired", "tasted", "window"])
        XCTAssertEqual(steps[1].state, .current)
        let window = try XCTUnwrap(steps.last)
        XCTAssertEqual(window.date, "2014 – 2040")
        XCTAssertEqual(window.shortDate, "2014 – 2040")
        XCTAssertEqual(window.state, .window(progress: nil))
    }

    func testAGivenOrRemovedBottleClosesOnItsYears() {
        let given = steps(gift: GiftInfo(giftedDate: now, recipientName: "Marie"))
        XCTAssertEqual(given.map(\.id), ["acquired", "end", "window"])
        let removed = steps(moves: [CellarMove(kind: .removed, date: now, place: "A1")])
        XCTAssertEqual(removed.map(\.id), ["acquired", "end", "window"])
    }

    func testABottleInTheCellarStillCountsDown() throws {
        let steps = steps(cellar: CellarInfo(row: "A", col: 1, dateIn: lastMonth, dateOut: nil))
        XCTAssertEqual(steps.suffix(2).map(\.id), ["today", "window"])
        XCTAssertNotEqual(steps.last?.date, "2014 – 2040")
        XCTAssertNotEqual(steps.last?.state, .window(progress: nil))
    }

    func testAnUnknownWindowOrAnEmptyHistoryAddsNothing() {
        XCTAssertEqual(steps(from: nil, until: nil, tasted: true).map(\.id), ["acquired", "tasted"])
        XCTAssertEqual(steps(from: 2040, until: 2014, tasted: true).map(\.id), ["acquired", "tasted"])
        XCTAssertEqual(steps(from: nil, tasted: true).last?.id, "window")
        XCTAssertTrue(steps(bought: false).isEmpty)
    }
}
