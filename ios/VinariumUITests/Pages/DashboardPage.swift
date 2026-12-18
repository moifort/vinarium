import XCTest

@MainActor
struct DashboardPage {
    let app: XCUIApplication

    @discardableResult
    func verify() throws -> Self {
        try app.navigationBars["Home"].waitOrFail()
        return self
    }

    @discardableResult
    func refresh() -> Self {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        start.press(forDuration: 0.1, thenDragTo: end)
        return self
    }

    func verifyBottleCount(_ expected: String) throws {
        let widget = try app.buttons["stat-bottles"].waitOrFail()
        XCTAssertTrue(widget.label.contains(expected), "stat-bottles label '\(widget.label)' should contain '\(expected)'")
    }

    func verifyTotalValue(_ expected: String) throws {
        let widget = try app.buttons["stat-value"].waitOrFail()
        XCTAssertTrue(widget.label.contains(expected), "stat-value label '\(widget.label)' should contain '\(expected)'")
    }

    func verifyJournalContains(_ wineName: String) throws {
        let predicate = NSPredicate(format: "label CONTAINS %@", wineName)
        let element = app.staticTexts.matching(predicate).firstMatch
        if !element.waitForExistence(timeout: 15) {
            let button = app.buttons.matching(predicate).firstMatch
            try button.waitOrFail(timeout: 2, "'\(wineName)' not found in journal")
        }
    }

    func verifyJournalShowsEntry() throws {
        // Each move card carries its direction as an identifier: its spoken label
        // starts with the arrow and the outlined tag, and a CONTAINS on "In" would
        // match "In cellar" whatever the cards show.
        try app.buttons["recent-move-entry"].firstMatch
            .waitOrFail(timeout: 15, "no entry card in the recent moves")
    }

    /// A favorite's tile on the "My favorites" shelf. The featured carousel's
    /// pagination dots carry the wine's name too, so the name alone would match
    /// a dot that only turns the slide.
    private func favoriteTile(_ wineName: String) -> XCUIElement {
        app.buttons.matching(identifier: "favorite-wine-shelf")
            .matching(NSPredicate(format: "label CONTAINS %@", wineName)).firstMatch
    }

    /// "My favorites" sits below the fold: scroll until its tile can be tapped.
    private func scrollToFavorite(_ wineName: String) -> XCUIElement {
        let tile = favoriteTile(wineName)
        if tile.waitForExistence(timeout: 15), tile.isHittable { return tile }
        for _ in 0..<4 where !(tile.exists && tile.isHittable) {
            app.swipeUp()
            _ = tile.waitForExistence(timeout: 3)
        }
        return tile
    }

    func verifyFavoritesContains(_ wineName: String) throws {
        let tile = scrollToFavorite(wineName)
        if tile.exists { return }
        print("Home accessibility tree:\n\(app.debugDescription)")
        try tile.waitOrFail(timeout: 1, "'\(wineName)' not found in favorites")
    }

    func tapWine(named name: String) throws -> WineDetailPage {
        try scrollToFavorite(name).tapOrFail()
        return WineDetailPage(app: app)
    }
}
