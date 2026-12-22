import XCTest

@MainActor
final class HybridLabelSettingsTest: XCTestCase {
    func testHybridModePersistsAndCanBeTurnedBackOff() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-debugGallery", "-debugScreen", "settings"]

        func openLab() throws -> XCUIElement {
            app.launch()
            try app.buttons["settings.lab"].firstMatch.waitOrFail().tap()
            return try app.switches["lab.hybridLabels"].firstMatch.waitOrFail()
        }

        let toggle = try openLab()
        let original = try XCTUnwrap(toggle.value as? String)
        let changed = original == "1" ? "0" : "1"
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, changed)
        app.terminate()
        let restored = try openLab()
        XCTAssertEqual(restored.value as? String, changed)
        restored.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertEqual(restored.value as? String, original)
    }
}
