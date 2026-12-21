import XCTest

@MainActor
final class ScannedBottleGalleryTest: XCTestCase {
    func testDrawnProfilesResolveShapeAndClosureIndependently() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-debugGallery", "-debugScreen", "drawnBottles"]
        app.launch()
        for (name, expected) in [
            ("Château-Chalon", "clavelin/wax"), ("Miraval", "taperedRose/capsule"),
            ("Rémy Martin XO", "decanter/stopper"), ("Woodford Reserve", "bourbon/wood"),
            ("Grolsch", "swingTop/swing"), ("Duvel", "belgian/crown"),
        ] {
            let item = try app.staticTexts[name].waitOrFail()
            XCTAssertTrue(app.frame.contains(item.frame))
            XCTAssertEqual(item.value as? String, expected)
        }
    }

    func testScannedWineSpiritAndBeerProfilesFitTheGallery() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-debugGallery", "-debugScreen", "scannedBottles"]
        app.launch()
        let examples = [
            ["Château Varenne", "Les Ormes", "Steinberg"],
            ["Aube", "Derval", "Cairn"],
            ["Sauge", "Sillage", "Abbaye du Lys"],
        ]
        for row in examples {
            var right: CGFloat = 0
            for name in row {
                let item = try app.staticTexts[name].waitOrFail()
                XCTAssertTrue(app.frame.contains(item.frame))
                XCTAssertGreaterThan(item.frame.minX, right)
                right = item.frame.maxX
            }
        }
        // A straight rosé overrides the regional waist, and neither a wide
        // decanter nor a beer can silently fall back to a stock bitmap.
        XCTAssertEqual(app.staticTexts["Aube"].value as? String, "bordeaux/capsule")
        XCTAssertEqual(app.staticTexts["Cairn"].value as? String, "square/wood")
        XCTAssertEqual(app.staticTexts["Sillage"].value as? String, "stubby/crown")
        XCTAssertEqual(app.staticTexts["Abbaye du Lys"].value as? String, "champagne/cage")
    }
}
