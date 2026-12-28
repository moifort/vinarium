import XCTest

/// A bottle scanned from a cellar goes there: from an empty cellar's own button, and from
/// the add button while that cellar is on screen.
final class ScanIntoCellarFlowTest: BaseUITest {

    func testABottleScannedFromACellarGoesThere() async throws {
        let tabBar = TabBarPage(app: app)

        // 1. An empty cellar with slots: its button leaves only the slot to pick.
        _ = try tabBar.goToCellar().verify()
        let gridReview = try scanFromEmptyCellar()
        try gridReview.saveWithoutChoosing()
        let confirmation = try PlacementPage(app: app).verify().selectPosition("A1")
        try confirmation.verify()
        try confirmation.tapDone()
        try app.buttons["cave-free-slot-A2"].waitOrFail("the cellar is not back with its free slots")

        // 2. A cupboard just created: nothing is asked, the bottle stands there.
        XCTAssertFalse(app.buttons["cellar-picker-all"].exists)
        _ = try tabBar.goToDashboard()
        try app.buttons["dashboard-settings-button"].tapOrFail()
        try app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Cellars'")).firstMatch.tapOrFail()
        try app.buttons["add-cellar-button"].tapOrFail()
        let name = try app.textFields["new-cellar-name"].waitOrFail()
        name.tap()
        try name.typeOrFail("Cupboard")
        try app.buttons["new-cellar-name-next"].tapOrFail()
        try app.buttons["cellar-layout-open"].tapOrFail()
        try app.buttons["cellar-row-Cupboard"].waitOrFail()
        try app.navigationBars.buttons.firstMatch.tapOrFail()
        try app.buttons["Close"].tapOrFail()
        _ = try tabBar.goToCellar().verify()
        try app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'cellar-picker-' AND label CONTAINS 'Cupboard'"))
            .firstMatch.tapOrFail()
        try app.staticTexts["The bottle will go in Cupboard."].waitOrFail()
        XCTAssertTrue(app.buttons["cellar-picker-all"].exists)
        XCTAssertEqual(app.staticTexts["cellar-title"].label, "Cupboard")
        let openReview = try scanFromEmptyCellar()
        try openReview.saveWithoutChoosing()
        try verifyConfirmed(in: "Cupboard")

        // 3. The add button, the cupboard on screen: the choice names it, then nothing is asked.
        try app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'cave-rail-card'")).firstMatch.waitOrFail()
        let scanner = try tabBar.openScanner()
        _ = try scanner.verify().captureLabel()
        try app.buttons["review-save-button"].tapOrFail()
        let choice = try app.buttons["choice-cellar"].firstMatch.waitOrFail()
        XCTAssertEqual(choice.label, "Put in Cupboard")
        choice.tap()
        try verifyConfirmed(in: "Cupboard")
    }

    private func scanFromEmptyCellar() throws -> ScanReviewPage {
        try app.buttons["cave-empty-scan"].tapOrFail()
        try app.buttons["add-wine-camera"].tapOrFail()
        return try ScanFlowPage(app: app).verify().captureLabel()
    }

    private func verifyConfirmed(in cellar: String) throws {
        try app.buttons["done-button"].waitOrFail("the bottle did not go straight to \(cellar)")
        XCTAssertTrue(app.staticTexts[cellar].exists)
        try ConfirmationPage(app: app).tapDone()
    }
}
