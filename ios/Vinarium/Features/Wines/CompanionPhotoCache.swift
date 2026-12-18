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

    private func snapshot(_ wineID: String) -> SnapshotCache<[String: Data]>? {
        guard let userID, userID == Auth.auth().currentUser?.uid else { return nil }
        let key = SHA256.hash(data: Data("\(userID)\u{0}\(wineID)".utf8))
            .map { String(format: "%02x", $0) }.joined()
        return SnapshotCache("tasting-\(key)", version: 1)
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
