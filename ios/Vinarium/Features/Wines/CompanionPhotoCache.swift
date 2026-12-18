import CryptoKit
import FirebaseAuth
import Foundation

/// Each viewer has one tasting per bottle. Never look up a portrait by name
/// across bottles or accounts. The snapshot directory is excluded from backup
/// and cleared on logout. The app can fall back to initials if iOS reclaims it.
struct CompanionPhotoCache: Sendable {
    private let userID: String?

    init(userID: String? = Auth.auth().currentUser?.uid) {
        self.userID = userID
    }

    private func key(_ wineID: String) -> String? {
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

    @concurrent func readPeople(for wineID: String) async -> WineContactPhotos {
        people(wineID)?.read() ?? WineContactPhotos()
    }

    @concurrent func savePeople(_ photos: WineContactPhotos, for wineID: String) async {
        guard let snapshot = people(wineID) else { return }
        if photos == WineContactPhotos() {
            snapshot.remove()
        } else {
            snapshot.write(photos)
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
            snapshot.write(photos)
        }
    }
}
