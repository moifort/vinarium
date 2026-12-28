import XCTest

/// Diagnostic only, never merged: replays the first name step and prints what it saw.
@MainActor
final class OnboardingProbeTest: XCTestCase {
    func testProbe() async throws {
        var lost = 0
        for round in 1...40 {
            let app = XCUIApplication()
            app.launchArguments = [
                "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                "-serverURL", "http://127.0.0.1:3000",
                "-uiTestAuthEmulator", "127.0.0.1:9099",
                "-uiTestAccount", "e2e-\(UUID().uuidString.lowercased())@vinarium.test",
                "-UITestPhoto",
            ]
            app.launch()
            guard app.buttons["onboarding-start"].waitForExistence(timeout: 90) else {
                print("PROBE \(round) no start"); app.terminate(); continue
            }
            app.buttons["onboarding-start"].tap()
            let field = app.textFields["onboarding-firstname-field"]
            guard field.waitForExistence(timeout: 30) else {
                print("PROBE \(round) START-LOST"); lost += 1; app.terminate(); continue
            }
            field.tap()
            field.typeText("Thibaut")
            let next = app.buttons["onboarding-firstname-next"]
            _ = next.waitForExistence(timeout: 30)
            let before = "value=\(field.value ?? "nil") enabled=\(next.isEnabled) frame=\(next.frame) keyboard=\(app.keyboards.firstMatch.exists ? "\(app.keyboards.firstMatch.frame)" : "none")"
            next.tap()
            if app.buttons["onboarding-preset-custom"].waitForExistence(timeout: 8) {
                print("PROBE \(round) ok \(before)")
            } else {
                lost += 1
                print("PROBE \(round) LOST \(before)")
                print("PROBE-TREE \(app.debugDescription)")
                if next.exists {
                    next.tap()
                    print("PROBE \(round) second tap -> \(app.buttons["onboarding-preset-custom"].waitForExistence(timeout: 8))")
                }
            }
            app.terminate()
        }
        print("PROBE lost=\(lost)")
        XCTAssertEqual(lost, 0)
    }
}
