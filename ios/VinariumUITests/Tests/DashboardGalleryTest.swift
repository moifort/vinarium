import XCTest

@MainActor
final class DashboardGalleryTest: XCTestCase {
    func testFeaturedWineAnnouncesItsOwnSlotStockAndCellar() throws {
        let app = open("dashboard")
        let hero = app.buttons.matching(identifier: "featured-wine")
        let first = try hero.firstMatch.waitOrFail()
        XCTAssertTrue(first.label.contains("Position B4, 3 bouteilles, Cave principale"))

        try app.buttons["Wehlener Sonnenuhr"].tapOrFail()
        let other = hero.matching(NSPredicate(format: "label CONTAINS %@", "Wehlener Sonnenuhr")).firstMatch
        try other.waitOrFail()
        XCTAssertTrue(other.label.contains("Position F10, Cave du garage"))
        XCTAssertFalse(other.label.contains("bouteille"))
    }

    private func open(_ screen: String, largeText: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-debugGallery", "-debugScreen", screen,
            "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR",
            "-UIPreferredContentSizeCategoryName", largeText
                ? UIContentSizeCategory.accessibilityExtraExtraExtraLarge.rawValue
                : UIContentSizeCategory.large.rawValue,
        ]
        app.launch()
        return app
    }

    func testRebuyOfferAndWebFallback() throws {
        let app = open("dashboardRebuy")
        let rose = app.buttons["rebuy-rose"]
        XCTAssertTrue(app.scrollTo(app.buttons["rebuy-charmes"]))
        XCTAssertTrue(rose.label.contains("29,90"))
        try rose.tapOrFail()
        try app.staticTexts["La Compagnie des Bonnes Bouteilles"].waitOrFail()
        XCTAssertTrue(app.links["rebuy-shop"].exists)
        XCTAssertTrue(app.links["rebuy-search"].exists)
        try app.buttons["rebuy-close"].tapOrFail()
        try app.buttons["rebuy-charmes"].tapOrFail()
        try app.staticTexts["Prix à vérifier"].waitOrFail()
        XCTAssertFalse(app.links["rebuy-shop"].exists)
        XCTAssertTrue(app.links["rebuy-search"].exists)
    }

    func testFilterChangesOnlyCellarTilesAndResetsVintage() throws {
        let app = open("dashboard")
        let hero = try app.buttons.matching(identifier: "featured-wine").firstMatch.waitOrFail()
        let original = hero.label
        let capacity = try app.staticTexts["cellar-capacity"].waitOrFail()
        XCTAssertTrue(capacity.label.contains("18 occupées sur 42"))
        let peak = app.buttons["cellar-vintage-2020"]
        let vintage = app.buttons["cellar-vintage-2016"]
        XCTAssertFalse(app.staticTexts["cellar-vintage-caption"].exists)
        XCTAssertTrue(peak.isSelected)
        XCTAssertEqual(peak.label, "2020 · 5 bouteilles")
        try vintage.tapOrFail()
        XCTAssertTrue(vintage.isSelected)
        XCTAssertEqual(vintage.label, "2016 · 1 bouteille")

        try app.buttons["cellar-filter-main"].tapOrFail()
        XCTAssertTrue(peak.isSelected)
        XCTAssertEqual(peak.label, "2020 · 4 bouteilles")
        XCTAssertTrue(capacity.label.contains("13 occupées sur 30"))
        XCTAssertFalse(app.buttons["cellar-vintage-2016"].exists)
        try app.buttons["cellar-filter-garage"].tapOrFail()
        XCTAssertTrue(capacity.label.contains("5 occupées sur 12"))
        XCTAssertEqual(app.staticTexts["cellar-wine-total"].label, "5, bouteilles")
        XCTAssertEqual(hero.label, original)
        XCTAssertTrue(app.buttons["stat-bottles"].label.contains("18"))
        try app.buttons["cellar-filter-all"].tapOrFail()
        XCTAssertTrue(peak.isSelected)
        XCTAssertEqual(peak.label, "2020 · 5 bouteilles")
    }

    func testRackShowsNineVintagesAndAnnouncesFullOccupancy() throws {
        let app = open("dashboardRack")
        let capacity = try app.staticTexts["cellar-capacity"].waitOrFail()
        XCTAssertTrue(capacity.label.contains("38 occupées sur 48"))
        for year in 2015...2023 {
            let bar = app.buttons["cellar-vintage-\(year)"]
            XCTAssertTrue(bar.isHittable)
            XCTAssertTrue(bar.label.hasPrefix(String(year)))
        }
    }

    func testLargeWineCountsKeepTheirFullValue() throws {
        for (screen, count) in [("dashboardLarge", "1248"), ("dashboardDeep", "12345")] {
            let app = open(screen)
            let total = try app.staticTexts["cellar-wine-total"].waitOrFail()
            XCTAssertEqual(total.label.filter(\.isNumber), count)
            XCTAssertTrue(total.label.contains("bouteilles"))
            XCTAssertTrue(app.buttons["cellar-vintage-2019"].isHittable)
        }
    }

    func testSingleCellarHasNoFilterAndEmptyHomeHasNoTiles() throws {
        let single = open("dashboardSingle")
        let capacity = try single.staticTexts["cellar-capacity"].waitOrFail()
        XCTAssertTrue(capacity.label.contains("17, places libres"))
        XCTAssertFalse(single.buttons["cellar-filter-all"].exists)
        let empty = open("dashboardEmpty")
        try empty.buttons["empty-home-scan"].waitOrFail()
        XCTAssertFalse(empty.staticTexts["cellar-capacity"].exists)
        XCTAssertFalse(empty.staticTexts["À racheter"].exists)
    }

    func testLargestTextStacksTheTiles() throws {
        let app = open("dashboardSingle", largeText: true)
        let distribution = try app.staticTexts["cellar-wine-total"].waitOrFail()
        let capacity = app.staticTexts["cellar-capacity"]
        XCTAssertTrue(app.scrollTo(capacity))
        XCTAssertLessThan(distribution.frame.maxY, capacity.frame.minY)
        XCTAssertTrue(app.scrollTo(app.buttons["cellar-vintage-2020"]))
    }

    func testEmptyAndNonWineCellars() throws {
        let app = open("dashboardCellars")
        let capacity = try app.staticTexts["cellar-capacity"].waitOrFail()
        let distribution = app.staticTexts["cellar-wine-total"]
        XCTAssertTrue(capacity.label.filter(\.isNumber).hasSuffix("10008"))
        try app.buttons["cellar-filter-empty"].tapOrFail()
        XCTAssertTrue(capacity.label.contains("0 occupées sur 1"))
        try app.buttons["cellar-filter-beer"].tapOrFail()
        XCTAssertTrue(capacity.label.contains("6 occupées sur 6"))
        XCTAssertTrue(distribution.label.hasPrefix("0,"))
        XCTAssertTrue(app.scrollTo(app.staticTexts["Aucun millésime"]))
    }
}
