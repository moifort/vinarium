import XCTest
@testable import Vinarium

@MainActor
final class PriceTrendTests: XCTestCase {
    private func trend(_ prices: Double...) -> PriceTrend? {
        PriceTrend(points: prices.enumerated().map {
            .init(price: $1, date: Date(timeIntervalSince1970: Double($0) * 2_592_000))
        })
    }

    func testNeedsTwoPricesToCompare() {
        XCTAssertNil(trend())
        XCTAssertNil(trend(24))
        XCTAssertNil(trend(0, 24))
        XCTAssertNotNil(trend(24, 34))
    }

    func testReadsTheChangeAgainstTheEntryPrice() throws {
        let up = try XCTUnwrap(trend(24, 20, 34))
        XCTAssertEqual(up.direction, .up)
        XCTAssertEqual(PriceTrend.label(for: up.change), "+42%")
        let down = try XCTUnwrap(trend(58, 49))
        XCTAssertEqual(down.direction, .down)
        XCTAssertEqual(PriceTrend.label(for: down.change), "−16%")
        XCTAssertEqual(trend(50, 54)?.direction, .flat)
        XCTAssertEqual(trend(50, 46)?.direction, .flat)
        XCTAssertEqual(trend(50, 56)?.direction, .up)
        XCTAssertEqual(trend(50, 44)?.direction, .down)
    }

    func testCurveFollowsDatesAndStaysInItsFrame() throws {
        let entry = PriceTrend.Point(price: 20, date: .init(timeIntervalSince1970: 0))
        let points = PriceCurve.points(
            try XCTUnwrap(PriceTrend(points: [
                entry, .init(price: 40, date: .init(timeIntervalSince1970: 900)), .init(price: 30, date: .init(timeIntervalSince1970: 1000)),
            ])),
            x: 0...100, y: 10...50
        )
        XCTAssertEqual(points.map(\.x), [0, 90, 100])
        XCTAssertEqual(points.map(\.y), [50, 10, 30])
        let bounds = PriceCurve.line(points).boundingRect
        XCTAssertEqual(bounds.minY, 10, accuracy: 0.01)
        XCTAssertEqual(bounds.maxY, 50, accuracy: 0.01)
    }

    func testAmountsCarryTheirSymbolAgainstTheFigure() {
        for eur in [18.0, 250, 3500, 24600] {
            XCTAssertNil(Money.glued(eur).firstMatch(of: /\s\D+$/), Money.glued(eur))
            XCTAssertNil(Money.short(eur).firstMatch(of: /\s/), Money.short(eur))
        }
        XCTAssertEqual(Money.short(18), Money.glued(18))
        if Money.displayCurrencyCode != "JPY" { XCTAssertTrue(Money.short(3500).contains("k")) }
    }

    func testABeerShowsNoPrice() {
        XCTAssertFalse(BeverageType.beer.showsPrice)
        XCTAssertTrue(BeverageType.allCases.filter { $0 != .beer }.allSatisfy(\.showsPrice))
        XCTAssertFalse(ScanReviewDraft.Field.price.applies(to: .beer))
        XCTAssertTrue(ScanReviewDraft.Field.price.applies(to: .spirit))
    }
}
