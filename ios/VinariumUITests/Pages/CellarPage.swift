import XCTest

@MainActor
struct CellarPage {
    let app: XCUIApplication

    @discardableResult
    func verify() throws -> Self {
        // The cave draws its own title: the cellar menu stands for it.
        try app.descendants(matching: .any)["cellar-picker"].waitOrFail()
        return self
    }

    /// From the journal back to the cave; nothing to do on the cave itself.
    func switchToCave() throws -> Self {
        let back = app.buttons["cellar-mode-Cave"]
        if back.exists { try back.tapOrFail() }
        return self
    }

    func switchToJournal() throws -> Self {
        try app.buttons["cellar-mode-Journal"].tapOrFail()
        return self
    }

    func verifyJournalShowsEntry() throws {
        try app.staticTexts["In"].waitOrFail("no entry row in the journal")
    }

    func verifyJournalShowsExit() throws {
        try app.staticTexts["Out"].waitOrFail("no exit row in the journal")
    }

    func tapWine(named name: String) throws -> WineDetailPage {
        let predicate = NSPredicate(format: "label CONTAINS %@", name)
        try app.buttons.matching(predicate).firstMatch.tapOrFail()
        return WineDetailPage(app: app)
    }
}
