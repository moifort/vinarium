import CryptoKit
import UIKit

/// The bottles already developed, kept on disk: a relaunch shows them at once instead of
/// working each one out again, one at a time. The files go with the account
/// (`SnapshotCaches`), and with the build that drew them: the next one may draw them otherwise.
@MainActor
enum BottlePrints {
    private nonisolated static let maxBytes = 80 * 1024 * 1024
    private static let prunedEvery = 100

    private nonisolated static let root = URL.cachesDirectory.appending(path: "bottles", directoryHint: .isDirectory)
    /// When this build was put on the phone.
    private nonisolated static let folder: URL = {
        let installed = Bundle.main.executableURL
            .flatMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
        return root.appending(path: "\(Int(installed?.timeIntervalSince1970 ?? 0))", directoryHint: .isDirectory)
    }()

    /// Bumped when an account leaves: a picture asked for before is not kept after.
    private(set) static var account = 0
    private static var written = 0

    /// The labels belong to the account that leaves.
    static func clear() {
        account += 1
        try? FileManager.default.removeItem(at: root)
    }

    /// `order` is made of values all the way down: what it prints says everything its picture
    /// depends on. Its `hashValue` changes at every launch.
    nonisolated static func name(of order: some Hashable) -> String {
        SHA256.hash(data: Data(String(describing: order).utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// `nil` when it was never developed, or the system reclaimed it.
    static func find(_ order: some Hashable & Sendable, scale: CGFloat) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            let file = folder.appending(path: name(of: order))
            guard let data = try? Data(contentsOf: file), let image = UIImage(data: data, scale: scale) else { return nil }
            // The last ones seen are the last ones pruned.
            try? FileManager.default.setAttributes([.modificationDate: Date.now], ofItemAtPath: file.path)
            // Decoded here rather than by the first frame that shows it.
            return image.preparingForDisplay() ?? image
        }.value
    }

    /// Away from the screen that asked. `account` is the one the picture was asked under. A
    /// failure only costs a development.
    static func keep(_ image: UIImage, for order: some Hashable & Sendable, account asked: Int) {
        guard asked == account else { return }
        let prunes = written.isMultiple(of: prunedEvery)
        written += 1
        Task.detached(priority: .utility) {
            if prunes { prune() }
            guard let data = image.pngData() else { return }
            let fresh = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: fresh) }
            guard (try? data.write(to: fresh)) != nil else { return }
            let file = folder.appending(path: name(of: order))
            // Moved in on the main actor, where the folder is cleared: never after the account left.
            await MainActor.run {
                guard asked == account else { return }
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try? FileManager.default.moveItem(at: fresh, to: file)
            }
        }
    }

    /// The pictures of an older build, then the ones unseen for longest.
    private nonisolated static func prune() {
        let files = FileManager.default
        for old in (try? files.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        where old.lastPathComponent != folder.lastPathComponent {
            try? files.removeItem(at: old)
        }
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        let prints = ((try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? [])
            .map { file in (file, try? file.resourceValues(forKeys: keys)) }
            .sorted { ($0.1?.contentModificationDate ?? .distantPast) > ($1.1?.contentModificationDate ?? .distantPast) }
        var kept = 0
        for (file, values) in prints {
            kept += values?.fileSize ?? 0
            if kept > maxBytes { try? files.removeItem(at: file) }
        }
    }
}
