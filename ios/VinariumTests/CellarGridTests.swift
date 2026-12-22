import XCTest
@testable import Vinarium

@MainActor
final class CellarGridTests: XCTestCase {
    /// The server orders by name and the rails by slot: a partial page would open the
    /// cave on some of its bottles, then reorder every rail once the rest arrived.
    func testEveryCellarIsReadWholeAtOnce() async {
        let wines = (0 ..< 45).map(Self.cuvee)
        let model = CellarGridViewModel(
            preview: CellarSnapshot(cuvees: [], cellars: CellarSummary.withCupboard),
            fetchPage: { _, _, _, _ in
                XCTFail("The cave asked for a second page")
                return CuveesPage(cuvees: [], hasMore: false)
            }
        )
        XCTAssertNil(model.selectedCellarId)

        await model.load { limit, _, _ in
            CellarOverview(
                cellars: CellarSummary.withCupboard,
                cuvees: CuveesPage(cuvees: Array(wines.prefix(limit)), hasMore: limit < wines.count)
            )
        }

        XCTAssertEqual(model.cuvees.count, wines.count)
        XCTAssertFalse(model.cuveesHasMore)
    }

    private static func cuvee(_ index: Int) -> CellarCuvee {
        let id = "wine-\(index)"
        return CellarCuvee(
            key: id,
            wine: Wine(id: id, name: id, isInCellar: true, createdAt: .now, updatedAt: .now),
            slots: []
        )
    }
}
