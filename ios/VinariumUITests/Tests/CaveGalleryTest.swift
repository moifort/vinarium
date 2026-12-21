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

    func testEveryCellarShowsOneRailPerCellarAndHeaderOpensIt() throws {
        let app = open()
        XCTAssertTrue(app.staticTexts["Caves"].waitForExistence(timeout: 5))
        let basHeader = try app.buttons["cave-cellar-header-bas"].waitOrFail()
        XCTAssertTrue(app.buttons["cave-cellar-header-garage"].exists)
        basHeader.tap()
        XCTAssertTrue(app.staticTexts["Cave du bas"].waitForExistence(timeout: 3))
        let pavillonA = try app.buttons["cave-rail-card-A-pavillon-1"].waitOrFail()
        let charmesA = try app.buttons["cave-rail-card-A-charmes-1"].waitOrFail()
        XCTAssertEqual(pavillonA.frame.minY, charmesA.frame.minY, accuracy: 1)
        XCTAssertLessThan(pavillonA.frame.maxX, charmesA.frame.minX)
        XCTAssertTrue(pavillonA.label.contains("01"))
        XCTAssertTrue(pavillonA.label.contains("05"))
        // Small cellar (6 columns) stays on a single line even when row B holds 5 cuvées.
        let bandolB = try app.buttons["cave-rail-card-B-bandol-1"].waitOrFail()
        let pavillonB = try app.buttons["cave-rail-card-B-pavillon-3"].waitOrFail()
        XCTAssertEqual(bandolB.frame.minY, pavillonB.frame.minY, accuracy: 1)
    }

    func testWideCellarUsesTwoLinesPerRail() throws {
        let app = open(cellar: "large")
        XCTAssertTrue(app.staticTexts["Cave large"].waitForExistence(timeout: 5))
        let pavillon = try app.buttons["cave-rail-card-A-pavillon-5"].waitOrFail()
        let charmes = try app.buttons["cave-rail-card-A-charmes-4"].waitOrFail()
        XCTAssertLessThan(pavillon.frame.maxY, charmes.frame.minY)
    }

    func testSearchShowsGridAndUnfoldsReserveMap() throws {
        let app = open()
        let field = try app.textFields["cave-search"].waitOrFail()
        field.tap()
        field.typeText("Pavillon")
        let card = try app.buttons["cave-card-pavillon-1"].waitOrFail()
        XCTAssertTrue(card.label.contains("bouteilles en cave"))
        try app.buttons["cave-reserve-pavillon-1-reserve"].tapOrFail()
        let fold = try app.buttons["cave-reserve-fold"].waitOrFail()
        XCTAssertGreaterThan(fold.frame.width, app.frame.width * 0.8)
        XCTAssertTrue(app.buttons["C08–10"].exists)
        XCTAssertTrue(app.buttons["cave-reserve-bottle-pavillon-8"].exists)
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
