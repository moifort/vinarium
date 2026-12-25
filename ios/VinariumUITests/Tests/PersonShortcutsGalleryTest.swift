import XCTest

/// The people already named, offered under every field that asks for one. The gallery
/// knows its own people: no account and no server.
@MainActor
final class PersonShortcutsGalleryTest: XCTestCase {
    private func open(_ screen: String, appearance: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-debugGallery", "-debugScreen", screen, "-debugAppearance", appearance,
            "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR",
        ]
        app.launch()
        return app
    }

    private func shortcut(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(identifier: "person-shortcut")[name].firstMatch
    }

    func testATapNamesSomeoneAndASecondOneTakesThemAway() throws {
        let app = open("giftSheet", appearance: "light")
        let sophie = try shortcut("Sophie Bernard", in: app).waitOrFail()
        let field = app.textFields["person-name"]
        XCTAssertFalse(sophie.isSelected)
        sophie.tap()
        XCTAssertTrue(sophie.wait(for: \.isSelected, toEqual: true, timeout: 5))
        XCTAssertEqual(field.value as? String, "Sophie Bernard")
        XCTAssertFalse(shortcut("Paul Durand", in: app).isSelected)
        sophie.tap()
        XCTAssertTrue(sophie.wait(for: \.isSelected, toEqual: false, timeout: 5))
        XCTAssertEqual(field.value as? String, "Nom")
    }

    func testTypingLeavesOnlyTheNamesThatMatch() throws {
        let app = open("giftSheet", appearance: "dark")
        let field = try app.textFields["person-name"].waitOrFail()
        field.tap()
        field.typeText("cam")
        try shortcut("Camille Roy", in: app).waitOrFail()
        XCTAssertTrue(shortcut("Sophie Bernard", in: app).waitForNonExistence(timeout: 5))
    }

    func testSeveralCompanionsAreAddedFromTheirPortraits() throws {
        let app = open("consumptionSheet", appearance: "light")
        try shortcut("Camille Roy", in: app).waitOrFail().tap()
        try shortcut("Julien Blanc", in: app).tapOrFail()
        let rows = app.buttons.matching(identifier: "wine-person-remove")
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 2)
        rows.firstMatch.tap()
        XCTAssertTrue(rows.element(boundBy: 1).waitForNonExistence(timeout: 5))
        XCTAssertFalse(shortcut("Camille Roy", in: app).isSelected)
        XCTAssertTrue(shortcut("Julien Blanc", in: app).isSelected)
    }
}
