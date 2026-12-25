import FirebaseAuth
import Foundation
import Observation

/// What the shortcuts read and write, as closures so a preview or a test brings its own.
struct KnownPeopleClient: Sendable {
    /// The names on the account's own bottles, as the server counts them.
    var fetch: @Sendable () async throws -> [KnownPerson]
    /// What this iPhone kept for an account, or `nil` when it kept nothing.
    var read: @Sendable (_ userID: String) async -> [KnownPerson]?
    var write: @Sendable (_ people: [KnownPerson], _ userID: String) async -> Void
    /// The portraits already kept with each bottle, by name.
    var portraits: @Sendable () async -> [String: Data]
}

extension KnownPeopleClient {
    static let live = KnownPeopleClient(
        fetch: { try await WineAPI.people() },
        read: { userID in await CompanionPhotoCache(userID: userID).readKnownPeople() },
        write: { people, userID in await CompanionPhotoCache(userID: userID).saveKnownPeople(people) },
        portraits: { await CompanionPhotoCache.portraitsByName() }
    )
}

/// The people already named on a bottle, one tap away wherever the app asks for one.
///
/// The list opens on what the iPhone kept. The server is asked once a field shows it, and
/// again only after something changed: nothing is requested at launch. A person is their
/// exact name, so a portrait picked once follows that name to the next bottle, on this
/// iPhone only.
@MainActor
@Observable
final class KnownPeople {
    private(set) var people: [KnownPerson] = []

    @ObservationIgnored private let client: KnownPeopleClient
    @ObservationIgnored private var userID: String?
    @ObservationIgnored private var isStale = true
    /// Nothing was kept yet: the first answer also picks up the portraits of past bottles.
    @ObservationIgnored private var needsPortraits = true
    @ObservationIgnored private var refreshing: Task<Void, Never>?
    @ObservationIgnored private var writing: Task<Void, Never>?

    init(client: KnownPeopleClient = .live) {
        self.client = client
    }

    /// Follows the session: an account opens on what this iPhone kept for it, and none
    /// leaves nothing behind.
    func open(for userID: String?) async {
        guard self.userID != userID else { return }
        refreshing?.cancel()
        refreshing = nil
        self.userID = userID
        people = []
        isStale = true
        needsPortraits = true
        guard let userID, let kept = await client.read(userID), self.userID == userID else { return }
        needsPortraits = false
        // Someone chosen while the file was read is already in the list.
        let chosen = Set(people.map(\.name))
        people += kept.filter { !chosen.contains($0.name) }
    }

    /// A bottle changed: the next field asks the server again.
    func markStale() {
        isStale = true
    }

    /// Asks the server when the list may be behind. The request outlives the sheet that
    /// wanted it, and a failure keeps the people already there.
    @discardableResult
    func refresh() -> Task<Void, Never>? {
        guard let userID, isStale, refreshing == nil else { return refreshing }
        isStale = false
        let task = Task {
            let start = Date.now
            do {
                let fetched = try await client.fetch()
                let portraits = needsPortraits ? await client.portraits() : [:]
                guard self.userID == userID, !Task.isCancelled else { return }
                adopt(fetched, portraits: portraits, since: start)
            } catch {
                guard self.userID == userID, !Task.isCancelled else { return }
                isStale = true
                _ = reportError(error)
            }
            refreshing = nil
        }
        refreshing = task
        return task
    }

    /// Puts the people just chosen first, without waiting for the server.
    func remember(_ chosen: [TastingCompanion], as role: PersonRole) {
        guard !chosen.isEmpty else { return }
        let now = Date.now
        for person in chosen {
            let index = people.firstIndex { $0.name == person.name } ?? people.endIndex
            if index == people.endIndex { people.append(KnownPerson(name: person.name)) }
            people[index].markChosen(as: role, at: now)
            people[index].thumbnail = person.thumbnail ?? people[index].thumbnail
        }
        keep()
    }

    /// The portrait of exactly this name.
    func portrait(of name: String) -> Data? {
        people.first { $0.name == name }?.thumbnail
    }

    /// The server's names, with what only this iPhone knows about them. Someone chosen
    /// since the request left is not in its answer yet, and stays.
    private func adopt(_ fetched: [KnownPerson], portraits: [String: Data], since start: Date) {
        needsPortraits = false
        let known = Dictionary(people.map { ($0.name, $0) }) { first, _ in first }
        let names = Set(fetched.map(\.name))
        people = fetched.map { person in
            var person = person
            person.lastChosen = known[person.name]?.lastChosen
            person.thumbnail = known[person.name]?.thumbnail ?? portraits[person.name]
            return person
        } + people.filter { !names.contains($0.name) && ($0.lastChosen ?? .distantPast) >= start }
        keep()
    }

    /// One write at a time, so the last list kept is the last one shown.
    private func keep() {
        guard let userID else { return }
        let (people, previous) = (people, writing)
        writing = Task {
            await previous?.value
            await client.write(people, userID)
        }
    }
}

extension KnownPeople {
    /// A cellar where a few friends were already named, without an account or a server.
    static var preview: KnownPeople {
        let store = KnownPeople(client: .init(
            fetch: { KnownPerson.previews }, read: { _ in nil }, write: { _, _ in }, portraits: { [:] }
        ))
        store.people = KnownPerson.previews
        return store
    }
}

extension KnownPerson {
    static let previews: [KnownPerson] = [
        .init(name: "Jean-Claude Mottet", gave: 3, tasted: 1),
        .init(name: "Sophie Bernard", gave: 2, received: 1),
        .init(name: "Paul Durand", gave: 1, received: 2),
        .init(name: "Camille Roy", tasted: 6),
        .init(name: "Julien Blanc", tasted: 4),
        .init(name: "Léa Martin", tasted: 2),
        .init(name: "Marc Lefèvre", recommended: 2),
    ]
}
