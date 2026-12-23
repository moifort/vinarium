import XCTest

@MainActor
struct CellarPage {
    let app: XCUIApplication

    @discardableResult
    func verify() throws -> Self {
        try app.staticTexts["cellar-title"].waitOrFail()
        return self
    }

    func tapWine(named name: String) throws -> WineDetailPage {
        let predicate = NSPredicate(format: "label CONTAINS %@", name)
        try app.buttons.matching(predicate).firstMatch.tapOrFail()
        return WineDetailPage(app: app)
    }
}
