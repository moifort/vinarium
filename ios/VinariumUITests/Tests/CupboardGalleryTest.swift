import XCTest

/// A cellar without slots on its preview data, through the debug gallery.
@MainActor
final class CupboardGalleryTest: XCTestCase {
    private func open(_ screen: String, cellar: String? = nil, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-debugGallery", "-debugScreen", screen, "-debugAppearance", "light",
            "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR",
        ] + (cellar.map { ["-debugCellar", $0] } ?? []) + extra
        app.launch()
        return app
    }

    func testTheCupboardShowsOneRailPerKindWithCountsAndNoSlot() throws {
        let app = open("cupboard", cellar: "placard")
        let whisky = try app.staticTexts["cave-kind-Whisky"].waitOrFail()
        let rum = try app.staticTexts["cave-kind-Rhum"].waitOrFail()
        XCTAssertLessThan(whisky.frame.minY, rum.frame.minY)
        XCTAssertEqual(whisky.label, "Whisky")
        // Two bottles say so, one says nothing, and neither tells a slot.
        let nikka = try app.buttons["cave-rail-card-Whisky-nikka-1"].waitOrFail()
        XCTAssertTrue(nikka.label.contains("2 bouteilles en cave"))
        let lagavulin = try app.buttons["cave-rail-card-Whisky-lagavulin-1"].waitOrFail()
        XCTAssertFalse(lagavulin.label.contains("bouteille"))
        XCTAssertFalse(lagavulin.label.contains("A2"))
        XCTAssertFalse(app.buttons["cave-free-only"].exists)
        XCTAssertEqual(app.textFields["cave-search"].placeholderValue, "Vin, domaine")
        app.swipeUp()
        // A spirit of no known kind keeps a rail of its own.
        XCTAssertTrue(app.staticTexts["cave-kind-Spiritueux"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'cave-free-slot'")).count, 0)
    }

    func testTheCupboardGivesEachWineColourItsRailBeforeTheSpirits() throws {
        let app = open("cupboardWines", cellar: "placard")
        let red = try app.staticTexts["cave-kind-Rouge"].waitOrFail()
        let white = try app.staticTexts["cave-kind-Blanc"].waitOrFail()
        let rosé = try app.staticTexts["cave-kind-Rosé"].waitOrFail()
        XCTAssertLessThan(red.frame.minY, white.frame.minY)
        XCTAssertLessThan(white.frame.minY, rosé.frame.minY)
        app.swipeUp()
        // A sparkling rosé goes with the sparkling wines; the whisky came in first and still comes after.
        let sparkling = try app.staticTexts["cave-kind-Pétillant"].waitOrFail()
        XCTAssertTrue(app.buttons["cave-rail-card-Pétillant-billecart-1"].exists)
        let whisky = try app.staticTexts["cave-kind-Whisky"].waitOrFail()
        XCTAssertLessThan(sparkling.frame.minY, whisky.frame.minY)
    }

    func testEveryCellarListsTheCupboardAsARailAmongTheOthers() throws {
        let app = open("cupboard")
        let header = try app.buttons["cave-cellar-header-placard"].waitOrFail()
        XCTAssertTrue(app.buttons["cave-cellar-header-bas"].exists)
        header.tap()
        XCTAssertTrue(app.staticTexts["cave-kind-Whisky"].waitForExistence(timeout: 3))
    }

    func testANewCellarAsksWhetherItHasSlots() throws {
        let app = open("cupboardLayout")
        XCTAssertTrue(app.buttons["cellar-layout-open"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["cellar-layout-grid"].exists)
    }

    func testPlacingOrMovingToTheCupboardIsOneButton() throws {
        for screen in ["cupboardPlacing", "cupboardPlacingOne", "cupboardMove"] {
            let app = open(screen)
            let button = try app.buttons["placement-open"].waitOrFail()
            XCTAssertEqual(button.label, "Ranger dans Placard", screen)
            XCTAssertFalse(app.buttons["A1"].exists, screen)
            XCTAssertFalse(app.textFields["slot-search"].exists, screen)
        }
    }

    func testABottleLeavesTheCupboardForAFreeSlot() throws {
        let app = open("cupboardMoveOut", extra: ["-debugHoldUndo"])
        try app.buttons["slot-search-open"].tapOrFail()
        let field = try app.textFields["slot-search"].waitOrFail()
        try field.typeOrFail("nikka")
        try app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'move-loose-'")).firstMatch.tapOrFail()
        XCTAssertTrue(app.buttons["move-undo"].waitForExistence(timeout: 3))
        let route = app.descendants(matching: .any)["move-route"].label
        XCTAssertTrue(route.contains("Placard"), route)
        XCTAssertTrue(route.contains("A03"), route)
    }

    func testTheWineSheetNamesTheCupboardAlone() throws {
        let app = open("wineDetailCupboard")
        let tile = try app.buttons["wine-detail-slot"].waitOrFail()
        XCTAssertTrue(tile.label.contains("Placard"))
        XCTAssertTrue(tile.label.contains("3 bouteilles"))
        XCTAssertFalse(tile.label.contains("A7"))
    }

    func testTheHomeLeavesTheCupboardOutOfTheCapacity() throws {
        let app = open("cupboardDashboard")
        let capacity = app.descendants(matching: .any)["cellar-capacity"]
        XCTAssertTrue(capacity.waitForExistence(timeout: 5))
        XCTAssertTrue(capacity.label.contains("17"), capacity.label)
        try app.buttons["cellar-filter-placard"].tapOrFail()
        XCTAssertTrue(capacity.label.contains("12"), capacity.label)
        XCTAssertFalse(capacity.label.contains("libre"), capacity.label)
    }
}
