import XCTest

/// The cave on its preview cellars, through the debug gallery: no account needed.
@MainActor
final class CaveGalleryTest: XCTestCase {
    private func open(cellar: String? = nil, screen: String = "cellar", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-debugGallery", "-debugScreen", screen, "-debugAppearance", "light",
            "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR",
        ] + (cellar.map { ["-debugCellar", $0] } ?? []) + extra
        app.launch()
        return app
    }

    func testJournalShowsGroupedExitsAndClosingPreservesTheCellarAndItsFreeSlots() throws {
        let app = open(cellar: "bas")
        try app.textFields["cave-search"].waitOrFail()
        XCTAssertFalse(app.buttons["cellar-picker-add"].exists)
        try app.buttons["cave-free-only"].tapOrFail()
        try app.buttons["cellar-journal"].tapOrFail()
        XCTAssertEqual(try app.staticTexts["journal-title"].waitOrFail().label, "Cave du bas")
        try app.segmentedControls.buttons["Sorties"].tapOrFail()
        let exit = try app.buttons["journal-exit"].firstMatch.waitOrFail()
        XCTAssertTrue(exit.label.contains("2 bouteilles sorties"))
        XCTAssertFalse(app.buttons["journal-entry"].exists)
        try app.segmentedControls.buttons["Entrées"].tapOrFail()
        try app.buttons["journal-entry"].firstMatch.waitOrFail()
        XCTAssertFalse(app.buttons["journal-exit"].exists)
        try app.buttons["journal-close"].tapOrFail()
        XCTAssertTrue(app.buttons["cellar-picker-bas"].isSelected)
        XCTAssertTrue(app.buttons["cave-free-only"].isSelected)
    }

    func testCachedCellarRefreshesInPlaceAndSurvivesAConnectionLoss() throws {
        let app = open(screen: "cellarRefresh")
        let pavillon = try app.buttons["cave-rail-card-bas-pavillon-1"].waitOrFail()
        let blanc = app.buttons["cave-rail-card-bas-blanc-1"]
        let original = pavillon.frame
        XCTAssertTrue(pavillon.label.contains("A05"))
        XCTAssertFalse(blanc.exists)
        capture("Cached cellar", app)
        pavillon.tap()
        XCTAssertTrue(blanc.waitForExistence(timeout: 3))
        XCTAssertTrue(pavillon.label.contains("A05"))
        XCTAssertTrue(app.buttons["cave-rail-card-bas-pavillon-2"].label.contains("A06"))
        XCTAssertEqual(pavillon.frame, original)
        capture("Refreshed cellar", app)
        pavillon.tap()
        XCTAssertTrue(app.otherElements["cave-refresh-offline"].waitForExistence(timeout: 3))
        XCTAssertTrue(blanc.exists)
        XCTAssertTrue(pavillon.label.contains("A05"))
    }

    func testReturningToAllKeepsTheSecondPageDuringRefresh() throws {
        let app = open(screen: "cellarReturn")
        let loaded = app.otherElements["cave-return-all-27-ready"]
        let first = app.buttons["cave-rail-card-placard-lagavulin-1"]
        let second = app.buttons["cave-rail-card-placard-nikka-1"]
        try loaded.waitOrFail()
        let original = second.frame
        XCTAssertLessThan(first.frame.maxY, original.minY)
        capture("All cellars after pagination", app)

        for scope in ["kitchen", "placard", "kitchen"] {
            try app.buttons["cellar-picker-\(scope)"].tapOrFail()
            let count = scope == "kitchen" ? 19 : 8
            try app.otherElements["cave-return-\(scope)-\(count)-ready"].waitOrFail()
        }
        try app.buttons["cellar-picker-all"].tapOrFail()
        // The reply is held until the tap, so a quick network cannot hide a regression.
        try app.otherElements["cave-return-all-27-waiting"].waitOrFail(timeout: 4)
        XCTAssertFalse(app.activityIndicators.firstMatch.exists)
        XCTAssertEqual(second.frame, original)
        capture("All cellars before reply", app)
        first.tap()
        try loaded.waitOrFail(timeout: 4)
        XCTAssertFalse(app.activityIndicators.firstMatch.exists)
        XCTAssertEqual(second.frame, original)
        capture("All cellars after reply", app)
    }

    private func capture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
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
        XCTAssertFalse(pavillonA.label.contains("05"))
        // Small cellar (6 columns) stays on a single line even when row B holds 5 bottles.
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

    func testASearchShowsACardPerWineFound() throws {
        let app = open(cellar: "bas")
        let field = try app.textFields["cave-search"].waitOrFail()
        field.tap()
        try app.buttons["cave-search-offer-white"].tapOrFail()
        XCTAssertTrue(app.buttons["cave-rail-card-A-pavillon-1"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["cave-found-charmes-1"].exists)
        try app.buttons["cave-search-offer-C"].tapOrFail()
        XCTAssertTrue(app.buttons["cave-found-charmes-1"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["cave-found-charmes-2"].exists)
        // Delete picks the last tag, then takes it out.
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertTrue(app.buttons["cave-search-tag-C"].exists)
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertTrue(app.buttons["cave-search-tag-C"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["cave-search-tag-white"].exists)
        try app.buttons["cave-search-clear"].tapOrFail()
        XCTAssertTrue(app.buttons["cave-rail-card-A-pavillon-1"].waitForExistence(timeout: 3))
    }

    func testASlotTypedBecomesItsTagAndShowsEvenFree() throws {
        let app = open(cellar: "bas")
        let field = try app.textFields["cave-search"].waitOrFail()
        field.tap()
        // The text becomes a tag, so the field holds nothing to check: see `typeOrFail`.
        field.typeText("c1 ")
        field.tap()
        XCTAssertTrue(app.buttons["cave-search-tag-C01"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["cave-free-slot-C1"].exists)
        XCTAssertFalse(app.buttons["cave-found-charmes-2"].exists)
        try app.buttons["cave-search-tag-C01"].tapOrFail()
        // The menu's own row, the same tag being offered behind it.
        try app.collectionViews.buttons["Rangée A"].tapOrFail()
        XCTAssertTrue(app.buttons["cave-found-pavillon-1"].waitForExistence(timeout: 3))
    }

    func testChangingCellarsKeepsTheQueryAndUpdatesTheTitleAndResults() throws {
        let app = open()
        let field = try app.textFields["cave-search"].waitOrFail()
        XCTAssertFalse(app.buttons["cellar-mode-Journal"].exists)
        XCTAssertTrue(app.buttons["cellar-picker-all"].isSelected)
        field.tap()
        try field.typeOrFail("Bandol")
        let bandol = try app.buttons["cave-found-bandol-1"].waitOrFail()
        let garage = try app.buttons["cellar-picker-garage"].waitOrFail()
        garage.tap()
        XCTAssertTrue(bandol.waitForNonExistence(timeout: 3))
        XCTAssertTrue(garage.isSelected)
        XCTAssertEqual(app.staticTexts["cellar-title"].label, "Garage")
        XCTAssertEqual(field.value as? String, "Bandol")
        try app.buttons["cellar-picker-all"].tapOrFail()
        XCTAssertTrue(bandol.waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["cellar-title"].label, "Caves")
    }

    func testAFreeSlotOpensTheMoveSheetDirectlyWithScanAndUndo() throws {
        let app = open(cellar: "bas", extra: ["-debugHoldUndo"])
        try app.buttons["cave-free-slot-C1"].tapOrFail()
        XCTAssertTrue(app.buttons["free-slot-scan"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["move-C1"].exists)
        // "a01" names the slot the way its tag reads it.
        try app.buttons["slot-search-open"].tapOrFail()
        let field = try app.textFields["slot-search"].waitOrFail()
        try field.typeOrFail("a01")
        XCTAssertTrue(app.buttons["move-A2"].waitForNonExistence(timeout: 3))
        try app.buttons["move-A1"].tapOrFail()
        let undo = try app.buttons["move-undo"].waitOrFail()
        let route = app.descendants(matching: .any)["move-route"]
        XCTAssertTrue(route.label.contains("A01"), route.label)
        XCTAssertTrue(route.label.contains("C01"), route.label)
        undo.tap()
        XCTAssertTrue(app.buttons["move-close"].waitForExistence(timeout: 3))
    }

    func testMovingABottleFiltersFreeSlotsAndExchangesInOneTap() throws {
        let app = open(screen: "bottleMove", extra: ["-debugHoldUndo"])
        let route = app.descendants(matching: .any)["move-route"]
        XCTAssertTrue(route.waitForExistence(timeout: 5))
        // Single cellar leaves its name out of the route.
        XCTAssertEqual(route.label, "De A01")
        try app.buttons["cave-free-only"].tapOrFail()
        XCTAssertTrue(app.buttons["move-A1"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["move-C1"].exists)
        try app.buttons["cave-free-only"].tapOrFail()
        XCTAssertTrue(app.buttons["move-A2"].waitForExistence(timeout: 3))
        try app.buttons["move-A2"].tapOrFail()
        let undo = try app.buttons["move-undo"].waitOrFail()
        XCTAssertTrue(route.label.contains("A01"), route.label)
        XCTAssertTrue(route.label.contains("A02"), route.label)
        undo.tap()
        XCTAssertTrue(app.buttons["move-close"].waitForExistence(timeout: 3))
    }

    func testFreeSlotsStepAsideWhileSearchingAndComeBack() throws {
        let app = open(cellar: "bas")
        try app.buttons["cave-free-only"].tapOrFail()
        XCTAssertTrue(app.buttons["cave-rail-card-A-pavillon-1"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["cave-free-slot-C1"].exists)
        let field = try app.textFields["cave-search"].waitOrFail()
        field.tap()
        field.typeText("Pavillon")
        XCTAssertTrue(app.buttons["cave-found-pavillon-1"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["cave-free-slot-C1"].exists)
        XCTAssertFalse(app.buttons["cave-free-only"].exists)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8))
        XCTAssertTrue(app.buttons["cave-free-slot-C1"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["cave-rail-card-A-pavillon-1"].exists)
    }
}
