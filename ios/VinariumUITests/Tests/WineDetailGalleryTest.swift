import XCTest

/// The gallery stores edits in memory. These checks need neither an account nor a server.
@MainActor
final class WineDetailGalleryTest: XCTestCase {
    private func open(_ screen: String, appearance: String, largeText: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-debugGallery", "-debugScreen", screen, "-debugAppearance", appearance,
            "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR",
            "-UIPreferredContentSizeCategoryName", largeText
                ? UIContentSizeCategory.accessibilityExtraExtraExtraLarge.rawValue
                : UIContentSizeCategory.large.rawValue,
        ]
        app.launch()
        return app
    }

    func testFavoriteWithoutRatingTogglesInPlaceAndTakesStars() throws {
        let app = open("wineDetailFavorite", appearance: "dark")
        let heart = try app.buttons["toolbar-favorite-button"].firstMatch.waitOrFail()
        let status = try app.images["hero-favorite"].firstMatch.waitOrFail()
        let rating = try app.descendants(matching: .any)["hero-rating"].firstMatch.waitOrFail()
        XCTAssertEqual(status.label, "Favori")
        XCTAssertFalse(app.staticTexts["Favori"].exists)
        XCTAssertLessThan(status.frame.maxX, rating.frame.minX)
        XCTAssertEqual(status.frame.midY, rating.frame.midY, accuracy: 1)
        XCTAssertTrue(rating.label.contains("0"))
        rating.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(rating.label, "Note : 3 sur 5")
        rating.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.5)).tap()
        XCTAssertEqual(rating.label, "Note : 5 sur 5")
        try heart.tapOrFail()
        XCTAssertTrue(status.waitForNonExistence(timeout: 5))
        XCTAssertTrue(rating.exists)
        try heart.tapOrFail()
        try status.waitOrFail()
        XCTAssertEqual(rating.label, "Note : 5 sur 5")
        XCTAssertEqual(heart.label, "Retirer des favoris")
        XCTAssertFalse(app.sheets.firstMatch.exists)
        let history = app.buttons["wine-history-fold"]
        XCTAssertTrue(app.scrollTo(history))
        try history.tapOrFail()
        XCTAssertFalse(app.staticTexts["Dégustée"].exists)
    }

    func testFavoriteKeepsEmptyCellarStarsAndIsIndependentOfTheRating() throws {
        let app = open("wineDetailUnrated", appearance: "light")
        let status = try app.descendants(matching: .any)["hero-favorite"].firstMatch.waitOrFail()
        let rating = try app.descendants(matching: .any)["hero-rating"].firstMatch.waitOrFail()
        XCTAssertLessThan(status.frame.maxX, rating.frame.minX)
        XCTAssertEqual(status.frame.midY, rating.frame.midY, accuracy: 1)
        XCTAssertTrue(rating.label.contains("0"))
        rating.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(rating.label.contains("3"))
        XCTAssertTrue(status.exists)
        try app.buttons["toolbar-favorite-button"].firstMatch.tapOrFail()
        XCTAssertTrue(status.waitForNonExistence(timeout: 5))
        XCTAssertTrue(rating.label.contains("3"))
    }

    func testAScrollFromTheStarsMovesThePageAndASlideRates() throws {
        let app = open("wineDetailOut", appearance: "light")
        let rating = try app.descendants(matching: .any)["hero-rating"].firstMatch.waitOrFail()
        let before = rating.frame.minY
        let stars = rating.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        stars.press(forDuration: 0.05, thenDragTo: stars.withOffset(CGVector(dx: 0, dy: -200)))
        XCTAssertLessThan(rating.frame.minY, before - 100)
        XCTAssertEqual(rating.label, "Note : 4 sur 5")
        app.swipeDown()
        let first = rating.coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5))
        first.press(forDuration: 0.05, thenDragTo: rating.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)))
        XCTAssertEqual(rating.label, "Note : 3 sur 5")
    }

    func testAScrollFromTheCellarTileMovesThePageAndASwipeChangesCellar() throws {
        let app = open("wineDetailCellars", appearance: "light")
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        let before = slot.frame.minY
        let tile = slot.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.5))
        tile.press(forDuration: 0.05, thenDragTo: tile.withOffset(CGVector(dx: 0, dy: -200)))
        XCTAssertLessThan(slot.frame.minY, before - 100)
        XCTAssertTrue(slot.label.hasPrefix("Cave du bas"))
        slot.swipeLeft()
        XCTAssertFalse(slot.label.hasPrefix("Cave du bas"))
    }

    func testAddingFavoriteKeepsTheRatingOutsideTheCellar() throws {
        let app = open("wineDetailOut", appearance: "dark")
        let rating = try app.descendants(matching: .any)["hero-rating"].firstMatch.waitOrFail()
        XCTAssertTrue(rating.label.contains("4"))
        try app.buttons["toolbar-favorite-button"].firstMatch.tapOrFail()
        let status = try app.descendants(matching: .any)["hero-favorite"].firstMatch.waitOrFail()
        XCTAssertLessThan(status.frame.maxX, rating.frame.minX)
        XCTAssertEqual(status.frame.midY, rating.frame.midY, accuracy: 1)
        XCTAssertTrue(rating.label.contains("4"))
        XCTAssertFalse(app.sheets.firstMatch.exists)
    }

    func testCellarAndLocationShareTheRowAndTheOwnerCanEditANote() throws {
        let app = open("wineDetail", appearance: "light")
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        XCTAssertLessThan(slot.frame.maxX, place.frame.minX)
        XCTAssertEqual(slot.frame.midY, place.frame.midY, accuracy: 1)
        XCTAssertEqual(slot.frame.height, 112, accuracy: 1)
        XCTAssertEqual(place.frame.height, slot.frame.height, accuracy: 1)
        XCTAssertTrue(slot.label.contains("A1"))
        XCTAssertTrue((slot.value as? String)?.contains("En cave depuis") == true)
        XCTAssertEqual(place.label, "Lieu de dégustation")
        XCTAssertEqual(place.value as? String, "Margaux, France")
        try editComment(in: app)
        XCTAssertTrue(app.buttons["remove-from-cellar-button"].exists)
    }

    func testAWineInSeveralCellarsSwitchesCellarFromTheTile() throws {
        let app = open("wineDetailCellars", appearance: "light")
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        XCTAssertTrue(slot.label.hasPrefix("Cave du bas"))
        slot.tap()
        let reserve = try app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Grande réserve'")).firstMatch.waitOrFail()
        attach(app, "wineDetailCellars-picker")
        reserve.tap()
        XCTAssertTrue(app.buttons["wine-detail-slot"].label.contains("C08–10"))
    }

    func testCrowdedSlotTagsScrollAndStillAnswerATap() throws {
        for (screen, x, y) in [("wineDetailCrowded", 0.88, 0.3), ("wineDetailCrowdedReserve", 0.82, 0.3)] {
            for appearance in ["light", "dark"] {
                let app = open(screen, appearance: appearance)
                let slot = try app.buttons["wine-detail-slot"].waitOrFail()
                attach(app, "\(screen)-\(appearance)")
                let tags = slot.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
                let before = slot.frame
                tags.press(forDuration: 0.05, thenDragTo: tags.withOffset(CGVector(dx: 0, dy: -40)))
                attach(app, "\(screen)-\(appearance)-scrolled")
                XCTAssertEqual(slot.frame.minY, before.minY, accuracy: 1, "the tags scroll, not the page")
                guard screen == "wineDetailCrowded" else { continue }
                tags.tap()
                XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Garage'")).firstMatch.waitForExistence(timeout: 3))
            }
        }
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTastedWineShowsBothContactsBelowThePlaceAndOpensItsTastingComment() throws {
        let app = open("wineDetailOut", appearance: "dark")
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        XCTAssertGreaterThan(place.frame.width, app.frame.width * 0.8)
        XCTAssertEqual(place.frame.height, 112, accuracy: 1)
        let company = try app.buttons["wine-add-company"].waitOrFail()
        let advice = try app.buttons["wine-add-recommendation"].waitOrFail()
        XCTAssertGreaterThan(company.frame.minY, place.frame.maxY)
        XCTAssertLessThan(company.frame.maxX, advice.frame.minX)
        XCTAssertEqual(company.frame.width, advice.frame.width, accuracy: 1)
        XCTAssertFalse(app.buttons["wine-detail-slot"].exists)
        XCTAssertFalse(app.buttons["remove-from-cellar-button"].exists)
        try editComment(in: app)
    }

    func testLargestTextStacksTheTilesAndKeepsTheAddAction() throws {
        let app = open("wineDetail", appearance: "light", largeText: true)
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        XCTAssertLessThan(slot.frame.maxY, place.frame.minY)
        XCTAssertEqual(slot.frame.width, place.frame.width, accuracy: 1)
        let add = app.buttons["add-attachment-button"]
        let company = app.buttons["wine-add-company"]
        XCTAssertTrue(app.scrollTo(company, maxSwipes: 15))
        XCTAssertTrue(app.scrollTo(add))
        XCTAssertEqual(add.label, "Pièce jointe")
        XCTAssertLessThan(company.frame.maxY, add.frame.minY)
        XCTAssertEqual(company.frame.width, add.frame.width, accuracy: 1)
    }

    private func unfoldHistory(_ app: XCUIApplication, attachmentCount: Int) throws {
        let fold = app.buttons["wine-history-fold"]
        XCTAssertTrue(app.scrollTo(fold))
        liftClearOfTheActionBar(fold, in: app)
        let title = try app.staticTexts["Historique"].waitOrFail()
        let badge = try app.descendants(matching: .any)["Pièces jointes"].firstMatch.waitOrFail()
        XCTAssertEqual(badge.value as? String, String(attachmentCount))
        XCTAssertEqual(badge.frame.minX - title.frame.maxX, 8, accuracy: 1)
        XCTAssertLessThan(badge.frame.maxX, fold.frame.minX)
        XCTAssertEqual(fold.label, "Voir plus")
        try fold.tapOrFail()
        guard fold.wait(for: \.label, toEqual: "Voir moins", timeout: 5) else {
            throw UITestFailure(message: "History did not expand after tapping Voir plus")
        }
        XCTAssertTrue(badge.waitForNonExistence(timeout: 5))
    }

    /// On shorter screens XCTest reports an element behind the bottom action bar as
    /// hittable, and the touch lands on the bar. Scroll it clear before touching it.
    private func liftClearOfTheActionBar(_ element: XCUIElement, in app: XCUIApplication) {
        guard element.frame.midY > app.frame.height * 0.75 else { return }
        let start = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.75))
        let end = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.45))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.5)
    }

    func testAttachmentsAreGroupedInHistoryAboveTheFacts() throws {
        let app = open("wineDetail", appearance: "dark")
        XCTAssertFalse(app.buttons["attachment-label"].exists)
        try unfoldHistory(app, attachmentCount: 2)
        let photo = try app.buttons["attachment-label"].waitOrFail()
        let invoice = try app.buttons["attachment-invoice"].waitOrFail()
        XCTAssertTrue(app.scrollTo(photo))
        liftClearOfTheActionBar(invoice, in: app)
        XCTAssertEqual(app.staticTexts.matching(identifier: "Pièces jointes ajoutées").count, 1)
        XCTAssertLessThan(photo.frame.maxY, app.buttons["wine-detail-edit"].frame.minY)
        XCTAssertEqual(invoice.frame.minX - photo.frame.maxX, 7, accuracy: 1)
        for tile in [photo, invoice] {
            XCTAssertEqual(tile.frame.width, 53, accuracy: 1)
            XCTAssertEqual(tile.frame.height, 53, accuracy: 1)
            XCTAssertTrue(tile.isHittable)
        }
        XCTAssertEqual(photo.label, "Étiquette")
        XCTAssertEqual(invoice.label, "facture.pdf")
        invoice.press(forDuration: 1)
        try app.buttons["Supprimer"].waitOrFail()
    }

    func testMissingDetailsFollowTheLastComment() throws {
        let app = open("wineDetailActions", appearance: "dark")
        let add = app.buttons["add-attachment-button"]
        XCTAssertTrue(app.scrollTo(add))
        let giver = try app.buttons["wine-add-giver"].waitOrFail()
        let advice = try app.buttons["wine-add-recommendation"].waitOrFail()
        XCTAssertEqual(add.label, "Pièce jointe")
        XCTAssertLessThan(app.buttons["wine-my-comment"].frame.maxY, giver.frame.minY)
        XCTAssertGreaterThan(advice.frame.minY, giver.frame.maxY)
        XCTAssertLessThan(advice.frame.maxX, add.frame.minX)
        let company = try app.buttons["wine-add-company"].waitOrFail()
        XCTAssertEqual(company.label, "Dégusté avec")
        XCTAssertEqual(giver.frame.minX - company.frame.maxX, 8, accuracy: 1)
        XCTAssertEqual(company.frame.minX, advice.frame.minX, accuracy: 1)
        XCTAssertEqual(giver.frame.maxX, add.frame.maxX, accuracy: 1)
        XCTAssertEqual(company.frame.minY, giver.frame.minY, accuracy: 1)
        XCTAssertEqual(advice.frame.minY, add.frame.minY, accuracy: 1)
        XCTAssertFalse(app.staticTexts["À compléter"].exists)
        // The folded history count still names the files for VoiceOver.
        // No separate gallery header should remain below the wine facts.
        let edit = app.buttons["wine-detail-edit"]
        for label in app.staticTexts.matching(identifier: "Pièces jointes").allElementsBoundByIndex {
            XCTAssertLessThan(label.frame.maxY, edit.frame.minY)
        }
    }

    func testCompanionsRemainEditableBeforeConsumption() throws {
        let app = open("wineDetailActions", appearance: "light")
        let company = app.buttons["wine-add-company"]
        XCTAssertTrue(app.scrollTo(company))
        app.swipeUp()
        try company.tapOrFail()
        let field = try app.textFields["wine-person-name"].waitOrFail(timeout: 5)
        let confirm = app.buttons["wine-people-confirm"]
        XCTAssertFalse(confirm.isEnabled)
        field.tap()
        // Typed text folds the keyboard, and the next touch brings it back with
        // the sheet: a button would move away under its own tap, so the field
        // takes that touch first.
        field.typeText("Camille")
        field.tap()
        try app.buttons["wine-person-add"].tapOrFail()
        field.typeText("Julien")
        field.tap()
        try confirm.tapOrFail()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        for _ in 0..<4 where !company.isHittable { app.swipeDown() }
        XCTAssertTrue(company.label.contains("Camille et Julien"))
        XCTAssertLessThan(company.frame.maxY, app.buttons["wine-history-fold"].frame.minY)
        try company.tapOrFail()
        try app.staticTexts["Camille"].waitOrFail(timeout: 5)
        XCTAssertTrue(app.staticTexts["Julien"].exists)
        XCTAssertFalse(confirm.isEnabled)
        let remove = app.buttons.matching(identifier: "wine-person-remove").firstMatch
        try remove.tapOrFail()
        try app.buttons["Annuler"].tapOrFail()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertTrue(company.label.contains("Camille et Julien"))

        try app.buttons["remove-from-cellar-button"].tapOrFail()
        try app.buttons["confirm-consumption-button"].waitOrFail(timeout: 5)
        XCTAssertTrue(app.staticTexts["Camille"].exists)
        XCTAssertTrue(app.staticTexts["Julien"].exists)
    }

    func testTastingShowsItsRatingBesideTheTitleAndOpensTheSameGroup() throws {
        let app = open("wineDetailOut", appearance: "light")
        let disclosure = app.buttons["wine-history-fold"]
        XCTAssertTrue(app.scrollTo(disclosure))
        if disclosure.frame.midY > app.frame.height * 0.75 {
            let from = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.75))
            from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.45)), withVelocity: .slow, thenHoldForDuration: 0.5)
        }
        try disclosure.tapOrFail()
        let group = try app.buttons["wine-history-company"].waitOrFail(timeout: 5)
        XCTAssertTrue(app.scrollTo(group))
        let title = try app.staticTexts["Dégustée"].waitOrFail(timeout: 5)
        XCTAssertFalse(app.descendants(matching: .any)["wine-history-rating"].exists)
        XCTAssertGreaterThan(group.frame.minY, title.frame.maxY)
        XCTAssertEqual(group.label, "Avec Jean, Marie")
        let exit = try app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Sortie de la cave")).firstMatch.waitOrFail()
        XCTAssertLessThan(exit.frame.maxY, title.frame.minY)
        XCTAssertTrue(exit.label.contains("A1"))
        try group.tapOrFail()
        try app.staticTexts["Jean"].waitOrFail(timeout: 5)
        try app.buttons.matching(identifier: "wine-person-remove").firstMatch.tapOrFail()
        try app.buttons["wine-people-confirm"].tapOrFail()
        XCTAssertTrue(group.wait(for: \.label, toEqual: "Avec Marie", timeout: 5))
        let company = app.buttons["wine-add-company"]
        for _ in 0..<4 where !company.isHittable { app.swipeDown() }
        XCTAssertTrue(company.label.contains("Marie"))
        XCTAssertFalse(company.label.contains("Jean"))
    }

    func testTastedWineCanClearTheLastCompanion() throws {
        let app = open("wineDetailOut", appearance: "dark")
        let company = app.buttons["wine-add-company"]
        XCTAssertTrue(app.scrollTo(company))
        XCTAssertTrue(company.label.contains("Jean et Marie"))
        try company.tapOrFail()
        let remove = app.buttons.matching(identifier: "wine-person-remove").firstMatch
        try remove.tapOrFail(timeout: 5)
        try remove.tapOrFail(timeout: 5)
        let confirm = app.buttons["wine-people-confirm"]
        try confirm.tapOrFail()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.scrollTo(company))
        XCTAssertEqual(company.label, "Dégusté avec")
        try company.tapOrFail()
        try app.textFields["wine-person-name"].waitOrFail(timeout: 5)
        XCTAssertFalse(remove.exists)
    }

    func testThePriceStandsBesideTheCellarAndThePlaceBesideTheGiver() throws {
        let app = open("wineDetailPriceGift", appearance: "light")
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        let price = try app.buttons["wine-detail-price"].waitOrFail()
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        let giver = try app.buttons["wine-add-giver"].waitOrFail()
        for (left, right) in [(slot, price), (place, giver)] {
            XCTAssertEqual(right.frame.minX - left.frame.maxX, 8, accuracy: 1)
            XCTAssertEqual(left.frame.minY, right.frame.minY, accuracy: 1)
            XCTAssertEqual(left.frame.width, right.frame.width, accuracy: 1)
            for card in [left, right] { XCTAssertEqual(card.frame.height, 112, accuracy: 1) }
        }
        XCTAssertEqual(place.frame.minY - slot.frame.maxY, 8, accuracy: 1)
        attach(app, "wineDetailPriceGift")
    }

    func testWithoutAPlaceALonePersonTakesItsOwnRow() throws {
        let app = open("wineDetailUnplaced", appearance: "light")
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        let price = try app.buttons["wine-detail-price"].waitOrFail()
        let giver = try app.buttons["wine-add-giver"].waitOrFail()
        XCTAssertFalse(app.buttons["wine-detail-location"].exists)
        XCTAssertEqual(giver.frame.minX, slot.frame.minX, accuracy: 1)
        XCTAssertEqual(giver.frame.maxX, price.frame.maxX, accuracy: 1)
        XCTAssertEqual(giver.frame.height, 112, accuracy: 1)
        attach(app, "wineDetailUnplaced")
    }

    func testAnUnknownPlaceIsAddedFromBelowTheComments() throws {
        let app = open("wineDetailBare", appearance: "dark")
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        XCTAssertGreaterThan(slot.frame.width, app.frame.width * 0.8)
        XCTAssertFalse(app.buttons["wine-detail-location"].exists)
        let add = app.buttons["add-attachment-button"]
        XCTAssertTrue(app.scrollTo(add))
        let place = try app.buttons["wine-add-place"].waitOrFail()
        let advice = try app.buttons["wine-add-recommendation"].waitOrFail()
        XCTAssertEqual(place.label, "Lieu")
        // Three to a row, then two.
        XCTAssertEqual(app.buttons["wine-add-company"].frame.minY, advice.frame.minY, accuracy: 1)
        XCTAssertGreaterThan(place.frame.minY, advice.frame.maxY)
        XCTAssertEqual(place.frame.width, add.frame.width, accuracy: 1)
        XCTAssertEqual(add.frame.minX - place.frame.maxX, 8, accuracy: 1)
        attach(app, "wineDetailBare")
    }

    func testMapAndSingleRecommenderShareOneRow() throws {
        let app = open("wineDetailSolo", appearance: "light")
        let place = try app.buttons["wine-detail-location"].waitOrFail()
        let advice = try app.buttons["wine-add-recommendation"].waitOrFail()
        XCTAssertEqual(place.frame.width, advice.frame.width, accuracy: 1)
        XCTAssertEqual(place.frame.height, advice.frame.height, accuracy: 1)
        XCTAssertEqual(place.frame.minY, advice.frame.minY, accuracy: 1)
        XCTAssertEqual(advice.frame.minX - place.frame.maxX, 8, accuracy: 1)
        XCTAssertTrue(advice.label.contains("Marie"))
        try advice.tapOrFail()
        try app.buttons["confirm-recommendation-button"].waitOrFail()
    }

    func testAddingAFileUnfoldsTheHistoryAndCreatesADatedGroup() throws {
        let app = open("wineDetailSolo", appearance: "light")
        let add = app.buttons["add-attachment-button"]
        XCTAssertTrue(app.scrollTo(add))
        XCTAssertFalse(app.descendants(matching: .any)["Pièces jointes"].exists)
        XCTAssertTrue(app.buttons["wine-add-company"].exists)
        try add.tapOrFail()
        let event = try app.staticTexts["Pièce jointe ajoutée"].waitOrFail()
        XCTAssertTrue(event.wait(for: \.isHittable, toEqual: true, timeout: 5))
        XCTAssertEqual(app.buttons["wine-history-fold"].label, "Voir moins")
        XCTAssertFalse(app.staticTexts["Pièces jointes"].exists)
    }

    func testAnUnknownPlaceStaysHiddenFromWhoCannotSetIt() throws {
        let app = open("wineDetailSharedUnplaced", appearance: "light")
        XCTAssertTrue(app.scrollTo(app.buttons["wine-add-company"]))
        XCTAssertFalse(app.buttons["wine-add-place"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["wine-detail-location"].exists)
    }

    func testATapBesideTheListOfCellarsOnlyClosesIt() throws {
        let app = open("wineDetailCellars", appearance: "light")
        let slot = try app.buttons["wine-detail-slot"].waitOrFail()
        let fold = app.buttons["wine-history-fold"]
        // Lift the history clear of the action bar, the cellar still on screen.
        for _ in 0..<4 where fold.frame.maxY > app.buttons["remove-from-cellar-button"].frame.minY {
            let tile = slot.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.5))
            tile.press(forDuration: 0.05, thenDragTo: tile.withOffset(CGVector(dx: 0, dy: -200)))
        }
        try slot.tapOrFail()
        let garage = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Garage")).firstMatch
        try garage.waitOrFail(timeout: 5)
        fold.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(garage.waitForNonExistence(timeout: 5))
        XCTAssertEqual(fold.label, "Voir plus")
    }

    func testSharedAttachmentsAreReadOnly() throws {
        let app = open("wineDetailShared", appearance: "light")
        try unfoldHistory(app, attachmentCount: 2)
        let invoice = app.buttons["attachment-invoice"]
        XCTAssertTrue(app.scrollTo(invoice))
        XCTAssertFalse(app.buttons["add-attachment-button"].exists)
        XCTAssertFalse(app.buttons["wine-add-giver"].isEnabled)
        XCTAssertFalse(app.buttons["wine-add-recommendation"].isEnabled)
        XCTAssertEqual(app.buttons["wine-add-company"].label, "Dégusté avec")
        invoice.press(forDuration: 1)
        XCTAssertFalse(app.buttons["Supprimer"].exists)
    }

    func testFiveFilesFillTheShelf() throws {
        let app = open("wineDetailFull", appearance: "light")
        try unfoldHistory(app, attachmentCount: 5)
        let first = app.buttons["attachment-file-1"]
        XCTAssertTrue(app.scrollTo(first))
        if !app.buttons["attachment-file-5"].isHittable { app.buttons["attachment-file-3"].swipeLeft() }
        let last = try app.buttons["attachment-file-5"].waitOrFail()
        XCTAssertTrue(last.isHittable)
        XCTAssertFalse(app.buttons["add-attachment-button"].exists)
    }

    /// The comment button opens the viewer's own comment in the composer, and what is
    /// saved shows in their bubble.
    private func editComment(in app: XCUIApplication) throws {
        try app.buttons["wine-detail-comments"].tapOrFail()
        let save = try app.buttons["wine-comment-save"].waitOrFail()
        XCTAssertFalse(save.isEnabled)
        let field = try app.descendants(matching: .any)["wine-comment-text"].firstMatch.waitOrFail()
        field.tap()
        // Typed after what the comment held already: see `typeOrFail`.
        field.typeText(" Cassis.")
        field.tap()
        XCTAssertTrue(save.isEnabled)
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
        let bubble = try app.buttons["wine-my-comment"].waitOrFail(timeout: 5)
        XCTAssertTrue(bubble.label.contains("Cassis."))
    }
}
