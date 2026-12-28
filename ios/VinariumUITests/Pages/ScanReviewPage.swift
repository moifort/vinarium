import XCTest

@MainActor
struct ScanReviewPage {
    let app: XCUIApplication

    @discardableResult
    func verify() throws -> Self {
        try app.navigationBars["Check the bottle"].waitOrFail()
        return self
    }

    /// The name is corrected on a sheet the title opens.
    func clearAndTypeName(_ name: String) throws -> Self {
        try app.buttons["review-identity"].tapOrFail()
        let nameField = try app.textFields["review-name-field"].waitOrFail()
        // Deleting character by character rather than triple-tapping to select:
        // the selection sometimes does not take, and the new name then lands
        // inside the scanned one ("Vin Test CadeaChâteau Vinarium") — a failure
        // that only surfaces three steps later, when the bottle cannot be found.
        for attempt in 1...2 {
            // Tapping the field puts the caret wherever the tap landed, mid-word,
            // and deletes only eat what is left of it. Tapping past the last
            // character (the field is trailing-aligned) puts it at the end.
            nameField.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
            let current = (nameField.value as? String) ?? ""
            if !current.isEmpty {
                nameField.typeText(
                    String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 5)
                )
            }
            nameField.typeText(name)
            if (nameField.value as? String) == name {
                // Brings the keyboard back before the button: see `typeOrFail`.
                nameField.tap()
                try app.buttons["review-details-confirm"].tapOrFail()
                return self
            }
            if attempt == 2 {
                let actual = (nameField.value as? String) ?? "<nil>"
                let message = "Name field holds '\(actual)' instead of '\(name)'"
                XCTFail(message)
                throw UITestFailure(message: message)
            }
        }
        return self
    }

    func typeRecommenderName(_ name: String) throws -> Self {
        let tile = app.buttons["wine-add-recommendation"].firstMatch
        app.scrollTo(tile)
        try tile.tapOrFail()
        let field = try app.textFields["recommendation-name-field"].waitOrFail()
        field.tap()
        try field.typeOrFail(name)
        try app.buttons["confirm-recommendation-button"].tapOrFail()
        return self
    }

    /// Opens the destination popup ("Add the bottle") then taps the requested choice.
    private func chooseDestination(_ identifier: String) throws {
        try app.buttons["review-save-button"].tapOrFail()
        // A confirmationDialog surfaces each button twice in the accessibility
        // tree, so an exact subscript query is ambiguous — same reason the
        // detail page's dialogs go through firstMatch.
        try app.buttons[identifier].firstMatch.tapOrFail()
    }

    /// Adds to the cellar, which chains into the placement step.
    func addToCellar() throws -> PlacementPage {
        try chooseDestination("choice-cellar")
        return PlacementPage(app: app)
    }

    /// Opened from an empty cellar's button: the bottle is meant for it, no popup.
    func saveWithoutChoosing() throws {
        try app.buttons["review-save-button"].tapOrFail()
        XCTAssertFalse(app.buttons["choice-cellar"].firstMatch.waitForExistence(timeout: 1))
    }

    /// Marks the bottle as a favorite with the heart in the bar.
    func markAsFavorite() throws -> Self {
        try app.buttons["toolbar-favorite-button"].firstMatch.tapOrFail()
        return self
    }

    func justSave() throws {
        try chooseDestination("choice-justSave")
    }
}
