import XCTest
@testable import Vinarium

/// Home and a bottle's history name the cellar of a slot, and shorten their dates.
@MainActor
final class MovementCellarTests: XCTestCase {
    private let lower = MovementCellar(id: "bas", name: "Cave du bas")!
    private let garage = MovementCellar(id: "garage", name: "Garage")!
    private let now = Date(timeIntervalSince1970: 1_798_070_400) // 24 December 2026

    func testAKnownCellarWithoutANameIsThePrimaryOneAndAnUnrecordedOneIsNone() {
        XCTAssertEqual(
            MovementCellar(id: "one", name: nil)?.name,
            CellarSummary(id: "one", name: nil, isPrimary: true).displayName
        )
        XCTAssertNil(MovementCellar(id: nil, name: nil))
    }

    func testACellarIsNamedAmongSeveralOrOnceGone() {
        XCTAssertTrue(lower.needsNaming(among: ["bas", "garage"]))
        XCTAssertFalse(lower.needsNaming(among: ["bas"]))
        XCTAssertTrue(garage.needsNaming(among: ["bas"]))
        XCTAssertFalse(lower.needsNaming(among: []))
    }

    // MARK: - Home

    private func event(
        _ cellar: MovementCellar?, place: BottlePlace = "C6", date: Date? = nil
    ) -> DashboardHistoryEvent {
        .init(
            type: "in", date: date ?? now, wineId: "a", wineName: "Les Charmes", wineBeverageType: .wine, wineSubtype: nil,
            wineColor: .white, wineVintage: 2020, place: place, rating: nil, memberName: nil, cellar: cellar
        )
    }

    func testHomeNamesTheCellarOnlyWhenTheSlotLeavesItInDoubt() {
        XCTAssertEqual(event(lower).activityItem(index: 0, cellarIDs: ["bas", "garage"]).cellar, lower)
        XCTAssertNil(event(lower).activityItem(index: 0, cellarIDs: ["bas"]).cellar)
        XCTAssertNil(event(nil).activityItem(index: 0, cellarIDs: ["bas", "garage"]).cellar)
    }

    func testACellarWithoutSlotsKeepsItsIdSoARenameKeepsItsColor() {
        let cupboard = MovementCellar(id: "p", name: "Placard")!
        XCTAssertEqual(event(cupboard, place: .cellar("Placard")).activityItem(index: 0, cellarIDs: ["p"]).cellar, cupboard)
        let start = WineTimeline.Step.Stop(place: "B3", cellar: cupboard)
        let end = WineTimeline.Step.Stop(place: .cellar("Bar"), cellar: cupboard)
        XCTAssertEqual(end.arriving(from: start).cellar?.id, "p")
    }

    func testAMoveCachedBeforeItsCellarWasKeptStillDecodes() throws {
        let data = try JSONEncoder().encode(event(lower))
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNotNil(json.removeValue(forKey: "cellar"))
        let old = try JSONDecoder().decode(DashboardHistoryEvent.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(old.cellar)
        XCTAssertEqual(old.place, "C6")

        let move = try JSONEncoder().encode(CellarMove(kind: .placed, date: now, place: "C6", cellar: lower))
        var moveJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: move) as? [String: Any])
        XCTAssertNotNil(moveJSON.removeValue(forKey: "cellar"))
        let oldMove = try JSONDecoder().decode(CellarMove.self, from: JSONSerialization.data(withJSONObject: moveJSON))
        XCTAssertNil(oldMove.cellar)
        XCTAssertEqual(oldMove.place, "C6")
    }

    // MARK: - History

    private func slots(_ moves: [CellarMove], cellars: [String]) -> [WineTimeline.Step.Slot] {
        WineDetailView.timeline(UserWineDetail(
            id: "wine", name: "Lafaurie", color: .white, domain: nil, vintage: 2009,
            appellation: nil, region: nil, country: nil, grapeVarieties: [], alcoholContent: nil,
            classification: nil, purchasePrice: nil, purchaseDate: nil, drinkFrom: nil, drinkUntil: nil,
            notes: nil, giftedBy: nil, createdAt: now, updatedAt: now,
            cellar: CellarInfo(row: "A", col: 1, dateIn: now, dateOut: nil),
            consumption: nil, gift: nil, recommendation: nil, moves: moves
        ), cellars: cellars.map { CellarSummary(id: $0, name: $0, isPrimary: false) }, now: now).compactMap(\.slot)
    }

    func testAMoveNamesBothCellarsAndNeitherInASingleOne() {
        let moves = [
            CellarMove(kind: .removed, date: now, place: "B3", cellar: lower),
            CellarMove(kind: .placed, date: now, place: "A1", cellar: garage),
        ]
        XCTAssertEqual(slots(moves, cellars: ["bas", "garage"]), [
            .move(from: .init(place: "B3", cellar: lower), to: .init(place: "A1", cellar: garage)),
        ])
        let inOne = moves.map { CellarMove(kind: $0.kind, date: $0.date, place: $0.place, cellar: lower) }
        XCTAssertEqual(slots(inOne, cellars: ["bas"]), [.move(from: "B3", to: "A1")])
    }

    func testAMoveInsideOneCellarNamesItOnceEvenAfterARename() {
        let renamed = MovementCellar(id: "bas", name: "Réserve")
        let start = WineTimeline.Step.Stop(place: "B3", cellar: lower)
        XCTAssertNil(WineTimeline.Step.Stop(place: "A1", cellar: renamed).arriving(from: start).namedCellar)
        XCTAssertEqual(WineTimeline.Step.Stop(place: "A1", cellar: garage).arriving(from: start).text, "Garage A1")
    }

    func testACellarWithoutSlotsIsNotNamedTwice() {
        let cupboard = WineTimeline.Step.Stop(place: .cellar("Placard"), cellar: .init(id: "p", name: "Placard"))
        XCTAssertNil(cupboard.namedCellar)
        XCTAssertEqual(cupboard.text, "Placard")
    }

    // MARK: - Dates

    func testAnAbbreviatedMonthLosesItsFullStopAndNothingElse() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let day = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 12)))
        let short = { (locale: String) in day.compact(.dateTime.day().month(.abbreviated).locale(Locale(identifier: locale))) }
        XCTAssertEqual(short("fr_FR"), "18 déc")
        XCTAssertEqual(short("de_DE"), "18. Dez")
        XCTAssertEqual(short("en_US"), "Dec 18")
        XCTAssertEqual(short("pt_BR"), "18 de dez")
        XCTAssertEqual(short("ja_JP"), "12月18日")
        XCTAssertEqual(
            day.compact(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "fr_FR"))), "18 déc 2026"
        )
    }

    func testVoiceOverHearsWholeWordsWhereTheScreenAbbreviates() throws {
        let today = event(nil, date: .now).activityItem(index: 0)
        XCTAssertEqual(today.dateLabel, String(localized: "Auj."))
        XCTAssertEqual(today.spokenDate, String(localized: "Aujourd’hui"))

        // Any September older than a week: its short form is a number in French.
        let year = Calendar.current.component(.year, from: .now) - 1
        let september = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: year, month: 9, day: 12, hour: 12)))
        let tasted = event(nil, date: september).activityItem(index: 0)
        let whole = september.formatted(.dateTime.month(.wide))
        XCTAssertFalse(try XCTUnwrap(tasted.dateLabel).contains(whole))
        XCTAssertTrue(try XCTUnwrap(tasted.spokenDate).contains(whole))
        XCTAssertTrue(try XCTUnwrap(tasted.spokenTastingSubtitle).contains(whole))
        let step = WineTimeline.Step(id: "in", symbol: "tray", title: "", occurredAt: september, date: september.compactDay)
        XCTAssertTrue(try XCTUnwrap(step.spokenDate).contains(whole))
    }
}
