import XCTest

@MainActor
struct WineListPage {
    let app: XCUIApplication

    /// The title follows the view shown: "All drinks" for the whole list, else the filter's own name.
    @discardableResult
    func verify(_ title: String = "All drinks") throws -> Self {
        try app.navigationBars[title].waitOrFail()
        return self
    }

    func verifyWineVisible(_ name: String) throws {
        let predicate = NSPredicate(format: "label CONTAINS %@", name)
        let element = app.staticTexts.matching(predicate).firstMatch
        // The list is fetched, so this waits on a round-trip. The shorter fallback
        // below only picks a different element type for something already there.
        if !element.waitForExistence(timeout: 15) {
            let button = app.buttons.matching(predicate).firstMatch
            try button.waitOrFail(timeout: 2, "Wine '\(name)' not visible")
        }
    }

    func verifyWineNotVisible(_ name: String) {
        let predicate = NSPredicate(format: "label CONTAINS %@", name)
        let element = app.staticTexts.matching(predicate).firstMatch
        XCTAssertFalse(element.waitForExistence(timeout: 2), "Wine '\(name)' should not be visible")
    }

    func switchToFavorites() throws -> Self { try show("My favorites") }

    func switchToAll() throws -> Self { try show("All") }

    /// Picks a view in the menu that also sorts.
    private func show(_ view: String) throws -> Self {
        try app.popUpButtons["winelist-sort-menu"].tapOrFail()
        // A pill may carry the same word.
        let rows = app.buttons.matching(NSPredicate(format: "label == %@ AND NOT identifier BEGINSWITH 'winelist-kind-'", view))
        try rows.firstMatch.tapOrFail()
        return self
    }

    func tapWine(named name: String) throws -> WineDetailPage {
        let predicate = NSPredicate(format: "label CONTAINS %@", name)
        try app.buttons.matching(predicate).firstMatch.tapOrFail()
        return WineDetailPage(app: app)
    }
}
