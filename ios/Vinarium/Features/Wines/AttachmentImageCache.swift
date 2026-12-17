import Foundation
import UIKit

/// Caches downloaded attachment images by their stable attachment id rather than
/// by their short-lived signed GCS URL (per stack rule 10-ios), in memory and on
/// disk, so reopening a wine sheet with photos shows them instantly without
/// re-downloading megabytes on every open.
final class AttachmentImageCache: @unchecked Sendable {
    static let shared = AttachmentImageCache()

    private let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 80
        cache.totalCostLimit = 40 * 1024 * 1024
        return cache
    }()

    private static var folder: URL {
        URL.cachesDirectory.appending(path: "attachments", directoryHint: .isDirectory)
    }

    private init() {}

    /// Fast memory lookup for instant frame-zero rendering.
    func cachedInMemory(id: String) -> UIImage? {
        memory.object(forKey: id as NSString)
    }

    /// Reads memory -> disk -> network, decoding off the main thread.
    func image(id: String, url: URL) async -> UIImage? {
        if let hit = memory.object(forKey: id as NSString) { return hit }
        #if DEBUG
        // The gallery's label is bundled with the app and has no HTTP response.
        if url.isFileURL, url.deletingLastPathComponent() == Bundle.main.resourceURL {
            return (try? Data(contentsOf: url)).flatMap(decode)
        }
        #endif
        let file = Self.fileURL(for: id)
        if let data = try? Data(contentsOf: file), let decoded = decode(data) {
            storeInMemory(decoded, id: id)
            return decoded
        }
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let decoded = decode(data)
        else { return nil }
        storeInMemory(decoded, id: id)
        Task.detached(priority: .utility) {
            try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
        return decoded
    }

    func remove(id: String) {
        memory.removeObject(forKey: id as NSString)
        try? FileManager.default.removeItem(at: Self.fileURL(for: id))
    }

    func clear() {
        memory.removeAllObjects()
        try? FileManager.default.removeItem(at: Self.folder)
    }

    private func decode(_ data: Data) -> UIImage? {
        guard let image = UIImage(data: data) else { return nil }
        return image.preparingForDisplay() ?? image
    }

    private func storeInMemory(_ image: UIImage, id: String) {
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        memory.setObject(image, forKey: id as NSString, cost: cost)
    }

    private static func fileURL(for id: String) -> URL {
        let safe = id.replacingOccurrences(of: "/", with: "_")
        return folder.appending(path: safe)
    }
}
