import XCTest

@MainActor
final class DashboardGalleryTest: XCTestCase {
    func testFeaturedWineAnnouncesItsOwnSlotStockAndCellar() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-debugGallery", "-debugScreen", "dashboard",
            "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR",
        ]
        app.launch()

        let hero = app.buttons.matching(identifier: "featured-wine")
        let first = try hero.firstMatch.waitOrFail()
        XCTAssertTrue(first.label.contains("Position B4, 3 bouteilles, Cave principale"))

        try app.buttons["Wehlener Sonnenuhr"].tapOrFail()
        let other = hero.matching(NSPredicate(format: "label CONTAINS %@", "Wehlener Sonnenuhr")).firstMatch
        try other.waitOrFail()
        XCTAssertTrue(other.label.contains("Position F10, Cave du garage"))
        XCTAssertFalse(other.label.contains("bouteille"))
    }
}
