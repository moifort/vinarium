import XCTest

/// The gallery stores edits in memory. These checks need neither an account nor a server.
@MainActor
final class WineDetailGalleryTest: XCTestCase {
    private func open(_ screen: String, appearance: String, largeText: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-debugGallery", "-debugScreen", screen, "-debugAppearance", appearance,
            "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR",
            "-UIPreferredContentSizeCategoryName", largeText
                ? UIContentSizeCategory.accessibilityExtraExtraExtraLarge.rawValue
                : UIContentSizeCategory.large.rawValue,
        ]
        app.launch()
        return app
    }

    func testCellarAndLocationShareTheRowAndTheOwnerCanEditANote() throws {
        let app = open("wineDetail", appearance: "light")
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        XCTAssertLessThan(slot.frame.maxX, place.frame.minX)
        XCTAssertEqual(slot.frame.midY, place.frame.midY, accuracy: 1)
        XCTAssertEqual(slot.frame.height, 112, accuracy: 1)
        XCTAssertEqual(place.frame.height, 112, accuracy: 1)
        XCTAssertTrue(slot.label.contains("A1"))
        XCTAssertTrue((slot.value as? String)?.contains("En cave depuis") == true)
        XCTAssertEqual(place.label, "Lieu de dégustation")
        XCTAssertEqual(place.value as? String, "Margaux, France")
        try editComment("wine-notes", in: app)
        XCTAssertTrue(app.buttons["remove-from-cellar-button"].exists)
    }

    func testTastedWineShowsOnlyThePlaceAndOpensItsTastingComment() throws {
        let app = open("wineDetailOut", appearance: "dark")
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        XCTAssertGreaterThan(place.frame.width, app.frame.width * 0.8)
        XCTAssertEqual(place.frame.height, 132, accuracy: 1)
        XCTAssertFalse(app.buttons["wine-detail-slot"].exists)
        XCTAssertFalse(app.buttons["remove-from-cellar-button"].exists)
        try editComment("wine-tasting-notes", in: app)
    }

    func testLargestTextStacksTheTilesAndKeepsTheAddAction() throws {
        let app = open("wineDetail", appearance: "light", largeText: true)
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        XCTAssertLessThan(slot.frame.maxY, place.frame.minY)
        XCTAssertEqual(slot.frame.width, place.frame.width, accuracy: 1)
        let add = app.buttons["add-attachment-button"]
        XCTAssertTrue(app.scrollTo(add, maxSwipes: 12))
        XCTAssertEqual(add.label, "Ajouter")
    }

    func testCompactAttachmentsFollowTheLastComment() throws {
        let app = open("wineDetail", appearance: "dark")
        let add = app.buttons["add-attachment-button"]
        XCTAssertTrue(app.scrollTo(add))
        let photo = try app.buttons["attachment-label"].waitOrFail()
        let invoice = try app.buttons["attachment-invoice"].waitOrFail()
        let note = try app.buttons["wine-notes"].waitOrFail()
        XCTAssertLessThan(note.frame.maxY, photo.frame.minY)
        XCTAssertEqual(photo.frame.minX, app.frame.minX + 24, accuracy: 1)
        XCTAssertEqual(invoice.frame.minX - photo.frame.maxX, 10, accuracy: 1)
        XCTAssertEqual(add.frame.minX - invoice.frame.maxX, 10, accuracy: 1)
        for tile in [photo, invoice, add] {
            XCTAssertEqual(tile.frame.width, 78, accuracy: 1)
            XCTAssertEqual(tile.frame.height, 78, accuracy: 1)
            XCTAssertTrue(tile.isHittable)
        }
        XCTAssertEqual(photo.label, "Étiquette")
        XCTAssertEqual(invoice.label, "facture.pdf")
        XCTAssertEqual(add.label, "Ajouter")
        invoice.press(forDuration: 1)
        try app.buttons["Supprimer"].waitOrFail()
    }

    func testSharedAttachmentsAreReadOnly() throws {
        let app = open("wineDetailShared", appearance: "light")
        let invoice = app.buttons["attachment-invoice"]
        XCTAssertTrue(app.scrollTo(invoice))
        XCTAssertFalse(app.buttons["add-attachment-button"].exists)
        invoice.press(forDuration: 1)
        XCTAssertFalse(app.buttons["Supprimer"].exists)
    }

    func testFiveFilesFillTheShelf() throws {
        let app = open("wineDetailFull", appearance: "light")
        let first = app.buttons["attachment-file-1"]
        XCTAssertTrue(app.scrollTo(first))
        app.buttons["attachment-file-3"].swipeLeft()
        let last = try app.buttons["attachment-file-5"].waitOrFail()
        XCTAssertTrue(last.isHittable)
        XCTAssertFalse(app.buttons["add-attachment-button"].exists)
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
