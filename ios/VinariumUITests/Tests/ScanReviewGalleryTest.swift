import XCTest

/// The review page of the gallery, which saves nothing: no account and no server needed.
@MainActor
final class ScanReviewGalleryTest: XCTestCase {
    private func open(_ screen: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-debugGallery", "-debugScreen", screen, "-debugAppearance", "dark",
            "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR",
        ]
        app.launch()
        return app
    }

    func testTheRatingAndThePlaceStandUnderTheNameAsOnTheWinesPage() throws {
        let app = open("scanReviewLocated")
        let name = try app.buttons["review-identity"].firstMatch.waitOrFail()
        let rating = try app.descendants(matching: .any)["hero-rating"].firstMatch.waitOrFail()
        let company = try app.buttons["wine-add-company"].waitOrFail()
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        XCTAssertLessThan(name.frame.maxY, rating.frame.minY)
        XCTAssertEqual(name.frame.midX, rating.frame.midX, accuracy: 1)
        XCTAssertLessThan(rating.frame.maxY, place.frame.minY)
        XCTAssertLessThan(company.frame.maxX, place.frame.minX)
        XCTAssertEqual(company.frame.width, place.frame.width, accuracy: 1)
        XCTAssertEqual(place.frame.height, 112, accuracy: 1)
        XCTAssertEqual(place.value as? String, "Aniane")
        // The date only shows once something was said.
        XCTAssertFalse(app.buttons["review-tasting-date"].exists)
        rating.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(rating.label, "Note : 3 sur 5")
        try app.buttons["review-tasting-date"].waitOrFail()
    }

    func testAnUnknownPlaceKeepsItsBox() throws {
        let known = try open("scanReviewLocated").buttons["wine-detail-location"].waitOrFail().frame
        let unknown = try open("scanReview").buttons["wine-add-place"].waitOrFail().frame
        XCTAssertEqual(known.minY, unknown.minY, accuracy: 1)
        XCTAssertEqual(known.width, unknown.width, accuracy: 1)
        XCTAssertEqual(known.height, unknown.height, accuracy: 1)
    }
}
