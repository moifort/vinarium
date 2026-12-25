import CryptoKit
import FirebaseAuth
import Foundation

/// Each viewer has one tasting per bottle, and one list of the people they already named,
/// whose portraits follow the exact name from bottle to bottle (`KnownPeople`). Never
/// across accounts: the snapshot directory is excluded from backup and cleared on logout.
/// The app can fall back to initials if iOS reclaims it.
struct CompanionPhotoCache: Sendable {
    private let userID: String?

    init(userID: String? = Auth.auth().currentUser?.uid) {
        self.userID = userID
    }

    /// Hashed with the account, `nil` once that account has left. The empty id is no
    /// bottle's: it keys what belongs to the account itself.
    private func key(_ wineID: String = "") -> String? {
        guard let userID, userID == Auth.auth().currentUser?.uid else { return nil }
        return SHA256.hash(data: Data("\(userID)\u{0}\(wineID)".utf8))
            .map { String(format: "%02x", $0) }.joined()
    }

    private func snapshot(_ wineID: String) -> SnapshotCache<[String: Data]>? {
        key(wineID).map { SnapshotCache("tasting-\($0)", version: 1) }
    }

    private func people(_ wineID: String) -> SnapshotCache<WineContactPhotos>? {
        key(wineID).map { SnapshotCache("wine-people-\($0)", version: 1) }
    }

    /// Signing out empties the folder. A write it overtook takes itself back.
    private func keep<Value>(_ value: Value, in snapshot: SnapshotCache<Value>) {
        snapshot.write(value)
        if userID != Auth.auth().currentUser?.uid { snapshot.remove() }
    }

    @concurrent func readPeople(for wineID: String) async -> WineContactPhotos {
        people(wineID)?.read() ?? WineContactPhotos()
    }

    @concurrent func savePeople(_ photos: WineContactPhotos, for wineID: String) async {
        guard let snapshot = people(wineID) else { return }
        if photos == WineContactPhotos() {
            snapshot.remove()
        } else {
            keep(photos, in: snapshot)
        }
    }

    @concurrent func read(for wineID: String) async -> [String: Data] {
        snapshot(wineID)?.read() ?? [:]
    }

    @concurrent func save(_ photos: [String: Data], for wineID: String) async {
        guard let snapshot = snapshot(wineID) else { return }
        if photos.isEmpty {
            snapshot.remove()
        } else {
            keep(photos, in: snapshot)
        }
    }

    private var knownPeople: SnapshotCache<[KnownPerson]>? {
        key().map { SnapshotCache("known-people-\($0)", version: 1) }
    }

    /// Read at once, as every screen's snapshot: the first sheet opens on it.
    func readKnownPeople() -> [KnownPerson]? {
        knownPeople?.read()
    }

    @concurrent func saveKnownPeople(_ people: [KnownPerson]) async {
        guard let knownPeople else { return }
        keep(people, in: knownPeople)
    }

    /// Every portrait kept with a bottle, by name, the latest file winning. Read once, the
    /// first time the list of known people is built: the folder only ever holds the
    /// account that is signed in.
    @concurrent static func portraitsByName() async -> [String: Data] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: SnapshotCaches.folder, includingPropertiesForKeys: [.contentModificationDateKey]
        )) ?? []
        func date(_ file: URL) -> Date {
            (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
        }
        return files.map { ($0, date($0)) }.sorted { $0.1 < $1.1 }.reduce(into: [:]) { portraits, file in
            let name = file.0.deletingPathExtension().lastPathComponent
            if name.hasPrefix("tasting-") {
                let company = SnapshotCache<[String: Data]>(name, version: 1).read() ?? [:]
                portraits.merge(company) { $1 }
            } else if name.hasPrefix("wine-people-") {
                let photos = SnapshotCache<WineContactPhotos>(name, version: 1).read()
                for person in [photos?.giver, photos?.recommender] {
                    if let person, let thumbnail = person.thumbnail { portraits[person.name] = thumbnail }
                }
            }
        }
    }
}
