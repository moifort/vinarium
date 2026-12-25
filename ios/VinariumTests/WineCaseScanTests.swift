import XCTest
@testable import Vinarium

@MainActor
final class WineCaseScanTests: XCTestCase {
    private actor Sent {
        private(set) var counts: [Int] = []
        func record(_ wines: [DetectedWine]) { counts = wines.map(\.count) }
    }

    /// The checklist of a photo showing `wines`.
    private func checklist(_ wines: [DetectedWine], sent: Sent = Sent()) async -> BottleScanViewModel {
        var client = BottleScanClient.preview
        let add = client.add
        client.detect = { _ in wines }
        client.add = { kept in
            await sent.record(kept)
            return try await add(kept)
        }
        let model = BottleScanViewModel(client: client)
        await model.detect(jpeg: Data([1]))
        return model
    }

    func testAnUnreadNumberBlocksTheAddUntilItIsGiven() async {
        let sent = Sent()
        let model = await checklist(DetectedWine.withCases, sent: sent)
        XCTAssertTrue(model.needsCount)
        await model.addKept()
        XCTAssertEqual(model.step, .checklist)
        var counts = await sent.counts
        XCTAssertEqual(counts, [])

        model.setCount(12, of: 1)
        XCTAssertFalse(model.needsCount)
        XCTAssertEqual(model.keptBottleCount, 6 + 12 + 3 + 1)
        await model.addKept()
        XCTAssertEqual(model.step, .placing)
        counts = await sent.counts
        XCTAssertEqual(counts, [6, 12, 3, 1])
        XCTAssertEqual(model.placement?.bottles.count, 22)
    }

    func testADroppedCaseNoLongerAsksAndComesBackAsking() async {
        let model = await checklist(DetectedWine.withCases)
        model.toggle(1)
        XCTAssertFalse(model.needsCount)
        model.toggle(1)
        XCTAssertTrue(model.needsCount)
    }

    func testCorrectingTheWineKeepsItsCase() async throws {
        let model = await checklist(DetectedWine.withCases)
        var correction = BottleCorrection(model.wines[0].label)
        correction.name = "Connétable Talbot"
        model.correct(0, with: correction)
        let wine = try XCTUnwrap(model.wines.first { $0.id == 0 })
        XCTAssertEqual(wine.label.name, "Connétable Talbot")
        XCTAssertTrue(wine.label.isCase)
        XCTAssertEqual(wine.label.caseSize, 6)
        XCTAssertEqual(wine.count, 6)
    }

    func testAnAddTakesSixtyBottlesAtMost() async {
        let model = await checklist([DetectedWine.withCases[0], DetectedWine.withCases[2]])
        model.setCount(90, of: 0)
        XCTAssertEqual(model.wines[0].count, 60)
        await model.addKept()
        XCTAssertEqual(model.step, .checklist)
        model.setCount(57, of: 0)
        await model.addKept()
        XCTAssertEqual(model.step, .placing)
    }

    func testTheSummaryCountsWhatThePhotoShowed() async {
        let model = await checklist(DetectedWine.withCases)
        let seen = model.wines.summary
        model.setCount(12, of: 1)
        model.setCount(1, of: 2)
        XCTAssertEqual(model.wines.summary, seen)
        XCTAssertTrue(seen.contains("4") && seen.contains("2"))
        XCTAssertFalse(DetectedWine.mixed.summary.isEmpty)
    }

    func testTheReviewAddsTheBottlesOfTheCase() {
        XCTAssertEqual(ScanReviewDraft(.preview).bottles, 1)
        XCTAssertFalse(ScanReviewDraft(.preview).isCase)
        XCTAssertEqual(ScanReviewDraft(.previewCase).submission(.cellar, traits: nil).bottles, 6)
        var unknown = ScanReviewDraft(.previewCaseUnknown)
        XCTAssertNil(unknown.bottles)
        unknown.bottles = 12
        XCTAssertEqual(unknown.submission(.justSave, traits: nil).bottles, 12)
    }

    /// Nothing the page can correct is left out of the grid, read or not. The name is above it.
    func testTheReviewShowsEveryFactOfTheBottle() {
        for type in BeverageType.allCases {
            var draft = ScanReviewDraft(.preview)
            draft.beverageType = type
            let shown = draft.facts.flatMap { ScanReviewDraft.fields(ofFact: $0.id) }
            let expected = ScanReviewDraft.Field.allCases.filter { $0 != .name && $0.applies(to: type) }
            XCTAssertEqual(Set(shown), Set(expected), "\(type)")
            XCTAssertEqual(shown.count, expected.count, "\(type)")
        }
        let grapes = ScanReviewDraft(.preview).facts.first { $0.id == "grapes" }
        XCTAssertEqual(grapes?.value, "Syrah, Mourvèdre, Cabernet Sauvignon, Counoise")
        XCTAssertTrue(ScanReviewDraft(.preview).facts.contains { $0.id == "cuvee" && $0.value == nil })
    }

    func testACaseDrawsNoLabelFromItsPhoto() {
        var label = ScanResult.preview
        label.labelTraits = BottleArtwork.LabelTraits(paper: 0xF4EFE4, ink: 0x222222, typeface: .garalde)
        XCTAssertNotNil(label.hybridLabelTraits)
        XCTAssertNil(label.cased(6).hybridLabelTraits)
    }
}
