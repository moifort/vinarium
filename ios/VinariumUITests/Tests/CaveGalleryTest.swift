import XCTest

/// The cave on its preview cellars, through the debug gallery: no account needed.
@MainActor
final class CaveGalleryTest: XCTestCase {
    private func open(cellar: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-debugGallery", "-debugScreen", "cellar", "-debugAppearance", "light",
            "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR",
        ] + (cellar.map { ["-debugCellar", $0] } ?? [])
        app.launch()
        return app
    }

    func testEveryCellarShowsOneCardPerWineWithItsStock() throws {
        let app = open()
        let card = try app.buttons["cave-card-pavillon-1"].waitOrFail()
        XCTAssertTrue(card.label.contains("9 bouteilles en cave"))
        XCTAssertTrue(app.staticTexts["Caves"].exists)
        let charmes = try app.buttons["cave-card-charmes-1"].waitOrFail()
        XCTAssertEqual(card.frame.minY, charmes.frame.minY, accuracy: 1)
        XCTAssertLessThan(card.frame.maxX, charmes.frame.minX)
    }

    func testAReserveLineUnfoldsTheCardAndItsLabelFoldsItBack() throws {
        let app = open()
        try app.buttons["cave-reserve-pavillon-1-reserve"].tapOrFail()
        let fold = try app.buttons["cave-reserve-fold"].waitOrFail()
        XCTAssertGreaterThan(fold.frame.width, app.frame.width * 0.8)
        XCTAssertTrue(app.buttons["C08–10"].exists)
        XCTAssertTrue(app.buttons["cave-reserve-bottle-pavillon-4"].exists)
        fold.tap()
        XCTAssertTrue(app.buttons["cave-reserve-fold"].waitForNonExistence(timeout: 3))
    }

    func testTheClockOpensTheJournalAndComesBack() throws {
        let app = open(cellar: "bas")
        XCTAssertTrue(app.staticTexts["Cave du bas"].waitForExistence(timeout: 5))
        try app.buttons["cellar-mode-Journal"].tapOrFail()
        try app.buttons["cellar-mode-Cave"].tapOrFail()
        XCTAssertTrue(app.descendants(matching: .any)["cellar-picker"].waitForExistence(timeout: 3))
    }
}
