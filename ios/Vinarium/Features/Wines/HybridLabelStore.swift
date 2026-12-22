import CryptoKit
import FirebaseAuth
import Foundation
import Observation

/// Only the rectified label is kept. Unlike a server snapshot it cannot be
/// downloaded again, so keep it in Application Support, excluded from backup.
struct HybridLabelStore: Sendable {
    static let preferenceKey = "vinarium.hybridLabels"
    static var enabled: Bool { UserDefaults.standard.bool(forKey: preferenceKey) }

    @MainActor @Observable
    final class Changes {
        fileprivate(set) var revision = 0
    }

    @MainActor static let changes = Changes()

    struct CachedCrop: Sendable {
        let jpeg: Data
        let fingerprint: Data
    }

    enum CacheLookup: Sendable {
        case hit(CachedCrop)
        case missing
    }

    private final class CacheBox: NSObject {
        let lookup: CacheLookup
        init(_ lookup: CacheLookup) { self.lookup = lookup }
    }

    @MainActor private static let memoryCache: NSCache<NSString, CacheBox> = {
        let cache = NSCache<NSString, CacheBox>()
        cache.countLimit = 400
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()

    @MainActor static func cached(for wineID: String) -> CacheLookup? {
        memoryCache.object(forKey: wineID as NSString)?.lookup
    }

    @MainActor static func remember(_ data: Data?, for wineID: String) -> CacheLookup {
        let lookup: CacheLookup = data.map {
            .hit(CachedCrop(jpeg: $0, fingerprint: Data(SHA256.hash(data: $0))))
        } ?? .missing
        let cost = data?.count ?? 16
        memoryCache.setObject(CacheBox(lookup), forKey: wineID as NSString, cost: cost)
        return lookup
    }

    private let userID = Auth.auth().currentUser?.uid
    private static let folder = URL.applicationSupportDirectory
        .appending(path: "HybridLabels", directoryHint: .isDirectory)

    private func file(for wineID: String) -> URL? {
        guard let userID, !wineID.isEmpty, userID == Auth.auth().currentUser?.uid else { return nil }
        let key = SHA256.hash(data: Data("\(userID)\u{0}\(wineID)".utf8))
            .map { String(format: "%02x", $0) }.joined()
        return Self.folder.appending(path: "\(key).jpg")
    }

    @concurrent func read(for wineID: String) async -> Data? {
        guard Self.enabled, let url = file(for: wineID) else { return nil }
        return try? Data(contentsOf: url)
    }

    @concurrent func save(_ labels: [String: Data]) async {
        guard Self.enabled, !labels.isEmpty else { return }
        var folder = Self.folder
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try folder.setResourceValues(values)
            for (id, data) in labels {
                guard let url = file(for: id), Self.enabled else { break }
                try data.write(to: url, options: [.atomic, .completeFileProtection])
                // Sign-out can race a background file write.
                if file(for: id) == nil { try? FileManager.default.removeItem(at: url) }
            }
        } catch {
            // A local storage failure must never turn a completed add into a retry.
        }
        await MainActor.run {
            Self.memoryCache.removeAllObjects()
            Self.changes.revision &+= 1
        }
    }

    @concurrent func remove(for wineID: String) async {
        guard let url = file(for: wineID) else { return }
        try? FileManager.default.removeItem(at: url)
        await MainActor.run {
            Self.memoryCache.removeObject(forKey: wineID as NSString)
            Self.changes.revision &+= 1
        }
    }

    @MainActor static func clear() {
        try? FileManager.default.removeItem(at: folder)
        memoryCache.removeAllObjects()
        changes.revision &+= 1
    }
}
