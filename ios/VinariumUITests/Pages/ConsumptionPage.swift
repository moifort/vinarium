import XCTest

@MainActor
struct ConsumptionPage {
    let app: XCUIApplication

    @discardableResult
    func verify() throws -> Self {
        try app.navigationBars["Consumption"].waitOrFail()
        return self
    }

    func tapStar(_ number: Int) throws -> Self {
        // The row is one control: a tap picks the star under it.
        let stars = app.descendants(matching: .any)["star-rating"]
        try stars.waitOrFail()
        // Each star is a title glyph and 12 pt of spacing, laid out around the centre.
        let step: CGFloat = 42
        stars.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: CGFloat(number - 3) * step, dy: 0))
            .tap()
        // "Rating: 5 out of 5": the first number is the rating.
        let read = stars.label.components(separatedBy: .decimalDigits.inverted).first { !$0.isEmpty }
        XCTAssertEqual(read, "\(number)", "the control reads \(stars.label)")
        return self
    }

    func typeTastingNotes(_ notes: String) -> Self {
        let notesField = app.textViews["Vos impressions..."]
        if notesField.waitForExistence(timeout: 15) {
            notesField.tap()
            notesField.typeText(notes)
        }
        return self
    }

    func tapConfirm() throws {
        try app.buttons["confirm-consumption-button"].tapOrFail()
    }
}
