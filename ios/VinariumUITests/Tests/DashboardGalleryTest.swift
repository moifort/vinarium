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

    func testRebuyRailShowsOfferThenSavedPriceThenSearch() throws {
        let app = open("dashboardRebuy")
        let rose = app.buttons["rebuy-rose"]
        let lulu = app.buttons["rebuy-lulu"]
        let charmes = app.buttons["rebuy-charmes"]
        XCTAssertTrue(app.scrollTo(rose))
        XCTAssertEqual(rose.frame.width, rose.frame.height, accuracy: 1)
        XCTAssertEqual(rose.frame.minY, lulu.frame.minY, accuracy: 1)
        XCTAssertLessThan(lulu.frame.maxX, app.frame.maxX)
        XCTAssertLessThan(charmes.frame.minX, app.frame.maxX)
        XCTAssertGreaterThan(charmes.frame.maxX, app.frame.maxX)
        XCTAssertFalse(rose.label.contains("Favori"))
        XCTAssertFalse(rose.label.contains("Note"))
        XCTAssertTrue(rose.label.contains("29,90"))
        XCTAssertFalse(rose.label.contains("26,00"))
        XCTAssertFalse(lulu.label.contains("Note"))
        XCTAssertTrue(lulu.label.contains("43,99"))
        let saved = app.descendants(matching: .any)["rebuy-saved-price"]
        try rose.tapOrFail()
        try app.staticTexts["La Compagnie des Bonnes Bouteilles"].waitOrFail()
        XCTAssertFalse(app.images["Favori"].exists)
        XCTAssertTrue(saved.label.contains("26,00"))
        XCTAssertTrue(app.links["rebuy-shop"].label.contains("Voir l’offre à 29,90"))
        XCTAssertEqual(app.links["rebuy-search"].label, "Comparer les prix")
        try app.buttons["rebuy-close"].tapOrFail()
        try lulu.tapOrFail()
        try saved.waitOrFail()
        XCTAssertTrue(saved.label.contains("43,99"))
        XCTAssertFalse(app.links["rebuy-shop"].exists)
        XCTAssertEqual(app.links["rebuy-search"].label, "Rechercher sur le web")
        try app.buttons["rebuy-close"].tapOrFail()
        lulu.swipeLeft()
        XCTAssertFalse(charmes.label.contains("Note"))
        XCTAssertTrue(charmes.label.contains("Chercher"))
        try charmes.tapOrFail()
        try app.links["rebuy-search"].waitOrFail()
        XCTAssertFalse(saved.exists)
        XCTAssertFalse(app.links["rebuy-shop"].exists)
        XCTAssertEqual(app.links["rebuy-search"].label, "Rechercher sur le web")
    }

    func testRebuyStacksCardsAtAccessibilitySizes() throws {
        let app = open("dashboardRebuy", largeText: true)
        let rose = app.buttons["rebuy-rose"]
        let lulu = app.buttons["rebuy-lulu"]
        XCTAssertTrue(app.scrollTo(rose, maxSwipes: 12))
        XCTAssertTrue(rose.label.contains("Domaine Tempier · 2025"))
        XCTAssertLessThan(rose.frame.maxY, lulu.frame.minY)
        XCTAssertTrue(app.scrollTo(lulu))
        XCTAssertTrue(lulu.label.contains("43,99"))
        try lulu.tapOrFail()
        try app.links["rebuy-search"].waitOrFail()
        XCTAssertTrue(app.scrollTo(app.links["rebuy-search"]))
    }

    /// The home opens under its bar, out of sight: a tap there is for the figures, and not for
    /// the bar, which answered by scrolling the page to its top.
    func testTheHiddenBarLeavesItsTapsToTheFigures() throws {
        let app = open("dashboard")
        let figure = try app.buttons["stat-bottles"].waitOrFail()
        let settings = app.buttons["dashboard-settings-button"]
        XCTAssertFalse(settings.exists && settings.isHittable)
        let opened = figure.frame
        figure.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(figure.frame.minY, opened.minY, accuracy: 1)
        // A page pushed gets the bar back whole, and the home hides it again on the return.
        try app.buttons.matching(identifier: "featured-wine").firstMatch.tapOrFail()
        try app.staticTexts["Fiche"].waitOrFail()
        try app.navigationBars.buttons.firstMatch.tapOrFail()
        try figure.waitOrFail()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(figure.frame.minY, opened.minY, accuracy: 1)
        figure.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(figure.frame.minY, opened.minY, accuracy: 1)
        // Called back, the bar answers again.
        app.swipeDown()
        try settings.waitOrFail()
        XCTAssertTrue(settings.isHittable)
    }

    func testFilterChangesOnlyCellarTilesAndResetsVintage() throws {
        let app = open("dashboard")
        let hero = try app.buttons.matching(identifier: "featured-wine").firstMatch.waitOrFail()
        let original = hero.label
        let capacity = try app.buttons["cellar-capacity"].waitOrFail()
        XCTAssertTrue(capacity.label.contains("18 occupées sur 42"))
        let peak = app.buttons["cellar-vintage-2020"]
        let vintage = app.buttons["cellar-vintage-2016"]
        let title = app.staticTexts["cellar-vintage-title"]
        XCTAssertEqual(title.label, "Millésimes")
        XCTAssertFalse(app.staticTexts["cellar-vintage-caption"].exists)
        XCTAssertTrue(peak.isSelected)
        XCTAssertEqual(peak.label, "2020 · 5 bouteilles")
        try vintage.tapOrFail()
        XCTAssertTrue(vintage.isSelected)
        XCTAssertEqual(vintage.label, "2016 · 1 bouteille")
        XCTAssertEqual(title.label, "1 bouteille de 2016")

        try app.buttons["cellar-filter-main"].tapOrFail()
        XCTAssertEqual(title.label, "Millésimes")
        XCTAssertTrue(peak.isSelected)
        XCTAssertEqual(peak.label, "2020 · 4 bouteilles")
        try peak.tapOrFail()
        XCTAssertEqual(title.label, "4 bouteilles de 2020")
        XCTAssertTrue(capacity.label.contains("13 occupées sur 30"))
        XCTAssertFalse(app.buttons["cellar-vintage-2016"].exists)
        try app.buttons["cellar-filter-garage"].tapOrFail()
        XCTAssertEqual(title.label, "Millésimes")
        XCTAssertTrue(capacity.label.contains("5 occupées sur 12"))
        XCTAssertEqual(app.staticTexts["cellar-bottle-total"].label, "5, bouteilles")
        XCTAssertEqual(hero.label, original)
        XCTAssertTrue(app.buttons["stat-bottles"].label.contains("18"))
        try app.buttons["cellar-filter-all"].tapOrFail()
        XCTAssertTrue(peak.isSelected)
        XCTAssertEqual(peak.label, "2020 · 5 bouteilles")
    }

    func testUnconfiguredCellarOpensSetupInsteadOfShowingDefaultSpace() throws {
        let app = open("dashboardUnconfigured")
        let configure = try app.buttons["cellar-configure"].waitOrFail()
        XCTAssertEqual(configure.label, "Configurer une cave")
        XCTAssertFalse(app.buttons["cellar-capacity"].exists)
        XCTAssertTrue(app.staticTexts["cellar-bottle-total"].label.contains("38"))
        XCTAssertTrue(app.buttons["cellar-vintage-2016"].isSelected)
        try configure.tapOrFail()
        try app.buttons["onboarding-preset-custom"].waitOrFail()
    }

    func testRackShowsNineVintagesAndAnnouncesFullOccupancy() throws {
        let app = open("dashboardRack")
        let capacity = try app.buttons["cellar-capacity"].waitOrFail()
        XCTAssertFalse(app.buttons["cellar-configure"].exists)
        XCTAssertTrue(capacity.label.contains("38 occupées sur 48"))
        for year in [1985] + Array(2016...2023) {
            let bar = app.buttons["cellar-vintage-\(year)"]
            XCTAssertTrue(bar.isHittable)
            XCTAssertTrue(bar.label.hasPrefix(String(year)))
        }
        let title = app.staticTexts["cellar-vintage-title"]
        let peak = app.buttons["cellar-vintage-2019"]
        let originalFrame = peak.frame
        XCTAssertEqual(title.label, "Millésimes")
        XCTAssertTrue(peak.isSelected)
        try peak.tapOrFail()
        XCTAssertEqual(title.label, "8 bouteilles de 2019")
        try app.buttons["cellar-vintage-2016"].tapOrFail()
        XCTAssertEqual(title.label, "5 bouteilles de 2016")
        XCTAssertEqual(peak.frame, originalFrame)
        try app.buttons["cellar-vintage-1985"].tapOrFail()
        XCTAssertEqual(title.label, "2 bouteilles de 1985")
        try app.buttons["cellar-vintage-2023"].tapOrFail()
        XCTAssertEqual(title.label, "1 bouteille de 2023")
    }

    func testLargeWineCountsKeepTheirFullValue() throws {
        for (screen, count) in [("dashboardLarge", "1248"), ("dashboardDeep", "12345")] {
            let app = open(screen)
            let total = try app.staticTexts["cellar-bottle-total"].waitOrFail()
            XCTAssertEqual(total.label.filter(\.isNumber), count)
            XCTAssertTrue(total.label.contains("bouteilles"))
            XCTAssertTrue(app.buttons["cellar-vintage-2019"].isHittable)
        }
    }

    func testSingleCellarHasNoFilterAndEmptyHomeHasNoTiles() throws {
        let single = open("dashboardSingle")
        let capacity = try single.buttons["cellar-capacity"].waitOrFail()
        XCTAssertTrue(capacity.label.contains("17, places libres"))
        XCTAssertFalse(single.buttons["cellar-filter-all"].exists)
        let empty = open("dashboardEmpty")
        try empty.buttons["empty-home-scan"].waitOrFail()
        XCTAssertFalse(empty.buttons["cellar-capacity"].exists)
        XCTAssertFalse(empty.staticTexts["À racheter"].exists)
    }

    func testLargestTextStacksTheTiles() throws {
        let app = open("dashboardSingle", largeText: true)
        let distribution = try app.staticTexts["cellar-bottle-total"].waitOrFail()
        let capacity = app.buttons["cellar-capacity"]
        XCTAssertTrue(app.scrollTo(capacity))
        XCTAssertLessThan(distribution.frame.maxY, capacity.frame.minY)
        XCTAssertTrue(app.scrollTo(app.buttons["cellar-vintage-2020"]))
    }

    func testEmptyAndNonWineCellars() throws {
        let app = open("dashboardCellars")
        let capacity = try app.buttons["cellar-capacity"].waitOrFail()
        let distribution = app.staticTexts["cellar-bottle-total"]
        XCTAssertTrue(capacity.label.filter(\.isNumber).hasSuffix("10008"))
        try app.buttons["cellar-filter-empty"].tapOrFail()
        XCTAssertTrue(capacity.label.contains("0 occupées sur 1"))
        XCTAssertTrue(app.scrollTo(app.staticTexts["Aucun millésime"]))
        try app.buttons["cellar-filter-beer"].tapOrFail()
        XCTAssertTrue(capacity.label.contains("6 occupées sur 6"))
        XCTAssertTrue(distribution.label.hasPrefix("6,"))
        XCTAssertTrue(app.scrollTo(app.staticTexts["cellar-last-added"]))
        XCTAssertFalse(app.staticTexts["Aucun millésime"].exists)
    }
}
