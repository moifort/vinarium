import XCTest

/// The gallery stores edits in memory. These checks need neither an account nor a server.
@MainActor
final class WineDetailGalleryTest: XCTestCase {
    private func open(_ screen: String, appearance: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-debugGallery", "-debugScreen", screen, "-debugAppearance", appearance]
        app.launch()
        return app
    }

    func testCellarAndLocationShareTheRowAndTheOwnerCanEditANote() throws {
        let app = open("wineDetail", appearance: "light")
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        XCTAssertLessThan(slot.frame.maxX, place.frame.minX)
        XCTAssertEqual(slot.frame.midY, place.frame.midY, accuracy: 1)
        try editComment("wine-notes", in: app)
        XCTAssertTrue(app.buttons["remove-from-cellar-button"].exists)
    }

    func testTastedWineShowsOnlyThePlaceAndOpensItsTastingComment() throws {
        let app = open("wineDetailOut", appearance: "dark")
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        XCTAssertGreaterThan(place.frame.width, app.frame.width * 0.8)
        XCTAssertFalse(app.buttons["wine-detail-slot"].exists)
        XCTAssertFalse(app.buttons["remove-from-cellar-button"].exists)
        try editComment("wine-tasting-notes", in: app)
    }

    func testTastingRatingAppearsWithTheCompanyOnlyInTheExpandedHistory() throws {
        let app = open("wineDetailOut", appearance: "dark")
        let fold = try app.buttons["wine-history-fold"].waitOrFail()
        let tasting = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS 'Jean' AND label CONTAINS 'Marie' AND label CONTAINS 'A1'")
        ).firstMatch
        XCTAssertFalse(tasting.exists)
        fold.tap()
        let row = try tasting.waitOrFail(timeout: 5)
        XCTAssertTrue(row.label.contains("2026"))
        XCTAssertTrue(row.label.contains("4"))
        XCTAssertTrue(row.label.contains("5"))
        fold.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))
    }

    private func editComment(_ identifier: String, in app: XCUIApplication) throws {
        try app.buttons["wine-detail-comments"].tapOrFail()
        let bubble = try app.buttons[identifier].waitOrFail()
        XCTAssertTrue(bubble.wait(for: \.isHittable, toEqual: true, timeout: 5))
        bubble.tap()
        let save = try app.buttons["wine-comment-save"].waitOrFail()
        XCTAssertFalse(save.isEnabled)
        let field = try app.descendants(matching: .any)["wine-comment-text"].firstMatch.waitOrFail()
        field.tap()
        field.typeText(" Cassis.")
        XCTAssertTrue(save.isEnabled)
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
        XCTAssertTrue(bubble.label.contains("Cassis."))
    }
}
