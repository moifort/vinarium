import os
import XCTest
@testable import Vinarium

@MainActor
final class KnownPeopleTests: XCTestCase {
    /// What a fake client was given, and what it kept.
    private final class Disk: Sendable {
        private let state: OSAllocatedUnfairLock<(kept: [KnownPerson]?, asked: Int)>
        init(_ kept: [KnownPerson]? = nil) { state = .init(uncheckedState: (kept, 0)) }
        var kept: [KnownPerson]? { state.withLock { $0.kept } }
        var asked: Int { state.withLock { $0.asked } }
        func write(_ people: [KnownPerson]) { state.withLock { $0.kept = people } }
        func ask() { state.withLock { $0.asked += 1 } }
    }

    private func client(
        _ disk: Disk, portraits: [String: Data] = [:],
        fetch: @escaping @Sendable () async throws -> [KnownPerson]
    ) -> KnownPeopleClient {
        KnownPeopleClient(
            fetch: { disk.ask(); return try await fetch() },
            read: { _ in disk.kept }, write: { people, _ in disk.write(people) },
            portraits: { portraits }
        )
    }

    private func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }

    // MARK: - Order and search

    func testWhoeverPlayedThisPartComesFirstThenTheLastChosen() {
        let people = [
            KnownPerson(name: "Camille", tasted: 9, lastChosen: date(500)),
            KnownPerson(name: "Paul", gave: 1),
            KnownPerson(name: "Sophie", gave: 4),
            KnownPerson(name: "Marc", gave: 1, lastChosen: date(100)),
        ]
        XCTAssertEqual(people.suggested(for: .giver, chosen: []), ["Marc", "Sophie", "Paul", "Camille"])
        XCTAssertEqual(people.suggested(for: .companion, chosen: []), ["Camille", "Marc", "Sophie", "Paul"])
        XCTAssertEqual(people.suggested(for: .giver, chosen: ["Camille"]).first, "Camille")
        XCTAssertEqual(people.suggested(for: .giver, chosen: ["Nobody"]).count, 4)
    }

    func testTypingFindsAWordOfTheNameWhateverTheAccents() {
        XCTAssertTrue("Léa Martin".matchesName(typed: "lea"))
        XCTAssertTrue("Léa Martin".matchesName(typed: "MAR"))
        XCTAssertTrue("Jean-Claude Mottet".matchesName(typed: "jean mot"))
        XCTAssertTrue("Jean-Claude Mottet".matchesName(typed: "cl"))
        XCTAssertFalse("Jean-Claude Mottet".matchesName(typed: "aude"))
        XCTAssertFalse("Jean-Claude Mottet".matchesName(typed: "jean x"))
    }

    func testAWholeKnownNameNarrowsNothing() {
        let names = ["Léa Martin", "Paul Durand"]
        XCTAssertEqual(names.narrowed(by: ""), names)
        XCTAssertEqual(names.narrowed(by: "Paul Durand"), names)
        XCTAssertEqual(names.narrowed(by: "du"), ["Paul Durand"])
        XCTAssertEqual(names.narrowed(by: "Nadia"), [])
    }

    func testTappingAShortcutTwiceTakesThePersonAway() {
        var people = [TastingCompanion(name: "Léa")]
        people.toggle(.init(name: "Paul"))
        XCTAssertEqual(people.names, ["Léa", "Paul"])
        people.toggle(.init(name: "Léa", thumbnail: Data([1])))
        XCTAssertEqual(people.names, ["Paul"])
    }

    // MARK: - Store

    func testTheServersNamesKeepWhatOnlyThisIPhoneKnows() async {
        let disk = Disk([
            KnownPerson(name: "Paul", gave: 1, lastChosen: date(10), thumbnail: Data([1])),
            KnownPerson(name: "Forgotten", gave: 1, lastChosen: date(10)),
        ])
        let store = KnownPeople(client: client(disk) { [.init(name: "Paul", gave: 2), .init(name: "Léa", tasted: 1)] })
        store.open(for: "me")
        XCTAssertEqual(store.people.map(\.name), ["Paul", "Forgotten"], "the iPhone's list shows at once")
        await store.refresh()?.value
        XCTAssertEqual(store.people, [
            KnownPerson(name: "Paul", gave: 2, lastChosen: date(10), thumbnail: Data([1])),
            KnownPerson(name: "Léa", tasted: 1),
        ])
    }

    func testTheFirstListPicksUpThePortraitsOfPastBottles() async {
        let disk = Disk()
        let store = KnownPeople(client: client(disk, portraits: ["Léa": Data([7])]) { [.init(name: "Léa", tasted: 1)] })
        store.open(for: "me")
        await store.refresh()?.value
        XCTAssertEqual(store.portrait(of: "Léa"), Data([7]))
        XCTAssertNil(store.portrait(of: "léa"), "a portrait follows the exact name only")
    }

    func testTheServerIsAskedOnceUntilSomethingChanges() async {
        let disk = Disk()
        let store = KnownPeople(client: client(disk) { [] })
        XCTAssertNil(store.refresh(), "nothing is asked without an account")
        store.open(for: "me")
        await store.refresh()?.value
        await store.refresh()?.value
        XCTAssertEqual(disk.asked, 1)
        store.markStale()
        await store.refresh()?.value
        XCTAssertEqual(disk.asked, 2)
    }

    func testAFailureKeepsThePeopleAndAsksAgain() async {
        let disk = Disk([KnownPerson(name: "Paul", gave: 1)])
        let store = KnownPeople(client: client(disk) { throw URLError(.notConnectedToInternet) })
        store.open(for: "me")
        await store.refresh()?.value
        XCTAssertEqual(store.people.map(\.name), ["Paul"])
        await store.refresh()?.value
        XCTAssertEqual(disk.asked, 2)
    }

    func testSomeoneChosenWhileTheServerAnswersStays() async {
        let (gate, open) = AsyncStream<Void>.makeStream()
        let disk = Disk()
        let store = KnownPeople(client: client(disk) {
            for await _ in gate { break }
            return [KnownPerson(name: "Paul", gave: 1)]
        })
        store.open(for: "me")
        let answer = store.refresh()
        while disk.asked == 0 { await Task.yield() }
        store.remember([.init(name: "Nadia", thumbnail: Data([3]))], as: .recipient)
        open.yield()
        await answer?.value
        XCTAssertEqual(store.people.map(\.name), ["Paul", "Nadia"])
        XCTAssertEqual(store.people.suggested(for: .recipient, chosen: []).first, "Nadia")
    }

    func testAContactWithoutAPhotoTakesTheKnownPortrait() {
        let store = KnownPeople(client: client(Disk([.init(name: "Léa", thumbnail: Data([7]))])) { [] })
        store.open(for: "me")
        XCTAssertEqual(store.completed(.init(name: "Léa")).thumbnail, Data([7]))
        XCTAssertEqual(store.completed(.init(name: "Léa", thumbnail: Data([8]))).thumbnail, Data([8]))
        XCTAssertNil(store.completed(.init(name: "Paul")).thumbnail)
    }

    func testChoosingSomeoneAgainWithoutAPortraitKeepsTheirs() {
        let store = KnownPeople(client: client(Disk()) { [] })
        store.open(for: "me")
        store.remember([.init(name: "Nadia", thumbnail: Data([3]))], as: .giver)
        store.remember([.init(name: "Nadia")], as: .companion)
        XCTAssertEqual(store.people.count, 1)
        XCTAssertEqual(store.portrait(of: "Nadia"), Data([3]))
        XCTAssertEqual(store.people[0].bottles(as: .giver), 1)
        XCTAssertEqual(store.people[0].bottles(as: .companion), 1)
    }

    func testAnAnswerThatArrivesAfterSigningOutIsDropped() async {
        let (gate, open) = AsyncStream<Void>.makeStream()
        let disk = Disk()
        let store = KnownPeople(client: client(disk) {
            for await _ in gate { break }
            return [KnownPerson(name: "Paul", gave: 1)]
        })
        store.open(for: "me")
        let answer = store.refresh()
        while disk.asked == 0 { await Task.yield() }
        store.open(for: nil)
        open.yield()
        await answer?.value
        XCTAssertTrue(store.people.isEmpty)
        XCTAssertNil(disk.kept)
    }
}
