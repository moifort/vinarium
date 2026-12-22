import XCTest

@MainActor
struct GiftPage {
    let app: XCUIApplication

    @discardableResult
    func verify() throws -> Self {
        try app.navigationBars["Give"].waitOrFail()
        return self
    }

    func typeRecipientName(_ name: String) -> Self {
        let field = app.textFields["Name"]
        if field.waitForExistence(timeout: 15) {
            field.tap()
            // Return folds the keyboard: typing hides it for a moment, and the sheet
            // jumping back up under the tap on Confirm would close it unsent.
            field.typeText(name + "\n")
        }
        return self
    }

    func tapConfirm() throws {
        try app.buttons["confirm-gift-button"].tapOrFail()
    }
}
