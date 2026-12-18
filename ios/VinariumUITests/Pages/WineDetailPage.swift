import XCTest

@MainActor
struct WineDetailPage {
    let app: XCUIApplication

    @discardableResult
    func verify() throws -> Self {
        // The page is pushed, not presented: its "..." menu is what marks it.
        try app.buttons["wine-detail-menu"].firstMatch.waitOrFail("Wine detail never opened")
        return self
    }

    func verifyWineName(_ name: String) throws {
        let predicate = NSPredicate(format: "label CONTAINS %@", name)
        try app.staticTexts.matching(predicate).firstMatch.waitOrFail("Wine name '\(name)' not found")
    }

    /// A bottle in the cellar docks its "Sortir de la cave" button under the page.
    func verifyCellarSection() throws {
        try app.buttons["remove-from-cellar-button"].firstMatch
            .waitOrFail("Bottle is not shown in the cellar")
    }

    func tapRemoveFromCellar() throws -> ConsumptionPage {
        try openRemovalDialog()
        try app.buttons["choice-consume"].firstMatch.tapOrFail()
        return ConsumptionPage(app: app)
    }

    func tapRemoveAndChooseGift() throws -> GiftPage {
        try openRemovalDialog()
        try app.buttons["choice-gift"].firstMatch.tapOrFail()
        return GiftPage(app: app)
    }

    /// The "Sortir de la cave" button docked under the page opens the dialog.
    private func openRemovalDialog() throws {
        try app.buttons["remove-from-cellar-button"].firstMatch.tapOrFail()
    }

    func verifyGiftSection() throws {
        // The history ends on "Given to <name>", or "Given" on the folded strip.
        let given = NSPredicate(format: "label BEGINSWITH %@", "Given")
        try app.staticTexts.matching(given).firstMatch.waitOrFail("Gift not found in the history")
    }

    func verifyRecommendationSection() throws {
        app.swipeUp()
        try app.descendants(matching: .any)["wine-recommendation-comment"].firstMatch
            .waitOrFail("Recommendation comment not found")
    }

    /// The toolbar heart updates the detail in place, independently of its rating.
    func addToFavorites() throws {
        let heart = app.navigationBars.buttons["toolbar-favorite-button"].firstMatch
        if heart.waitForExistence(timeout: 5) {
            try heart.tapOrFail()
        } else {
            try app.navigationBars.buttons["Add to favorites"].firstMatch.tapOrFail()
        }
        try app.descendants(matching: .any)["hero-favorite"].firstMatch.waitOrFail("Favorite did not appear")
    }

    func tapDelete() throws {
        try tapMenuItem(identifier: "delete-wine-button", label: "Delete")
        try app.buttons["choice-delete"].firstMatch.tapOrFail()
    }

    /// Opens the "..." menu and taps one of its items. SwiftUI does not carry
    /// `accessibilityIdentifier` onto the items of a `Menu` — they come out as
    /// system elements labelled by their title — so the label is what actually
    /// matches; the identifier is tried first in case a future iOS propagates it.
    private func tapMenuItem(identifier: String, label: String) throws {
        try app.buttons["wine-detail-menu"].tapOrFail()
        let byIdentifier = app.buttons[identifier].firstMatch
        if byIdentifier.waitForExistence(timeout: 2) {
            byIdentifier.tap()
            return
        }
        try app.buttons[label].firstMatch.tapOrFail()
    }

    /// The page is pushed: the system's Back button, the bar's first, closes it.
    func close() throws {
        try app.navigationBars.buttons.element(boundBy: 0).tapOrFail()
    }
}
