import Foundation
import os

/// Bounded memory + disk screen snapshot for recently opened wine detail pages.
/// Reopening a wine — even after relaunching the app — renders the full page
/// immediately on frame zero while a silent background refresh verifies freshness
/// with the server. Also deduplicates in-flight fetches so tapping a row can kick
/// off the network call before the push transition begins. Cleared on sign-out
/// and account deletion via `SnapshotCaches.clear()`, and updated or invalidated
/// on every mutation.
final class WineDetailCache: @unchecked Sendable {
    static let shared = WineDetailCache()

    struct Entry: Sendable {
        let detail: UserWineDetail
        let cellars: [CellarSummary]
    }

    private struct DiskEntry: Codable {
        let version: Int
        let detail: UserWineDetail
    }

    private struct State {
        var entries: [String: Entry] = [:]
        var order: [String] = []
        var latestCellars: [CellarSummary] = []
        var loadedCellarsFromDisk = false
        var inFlight: [String: (token: UUID, task: Task<Entry, Error>)] = [:]
        var writesSincePrune = 0
    }

    private static let diskVersion = 2
    private let maxEntries = 60
    private let maxDiskEntries = 120
    private let lock = OSAllocatedUnfairLock(initialState: State())
    private let cellarsSnapshot = SnapshotCache<[CellarSummary]>("wine-detail-cellars", version: 2)

    private static var folder: URL {
        SnapshotCaches.folder.appending(path: "wine-details", directoryHint: .isDirectory)
    }

    private init() {}

    var latestCellars: [CellarSummary] {
        let existing: [CellarSummary]? = lock.withLock { state in
            if !state.latestCellars.isEmpty || state.loadedCellarsFromDisk {
                return state.latestCellars
            }
            return nil
        }
        if let existing { return existing }
        let diskCellars = cellarsSnapshot.read() ?? []
        return lock.withLock { state in
            state.loadedCellarsFromDisk = true
            if state.latestCellars.isEmpty { state.latestCellars = diskCellars }
            return state.latestCellars
        }
    }

    func entry(for id: String) -> Entry? {
        if let hit = lock.withLock({ state -> Entry? in
            guard let hit = state.entries[id] else { return nil }
            state.order.removeAll { $0 == id }
            state.order.append(id)
            return hit
        }) {
            return hit
        }
        // Cold memory miss (e.g. after app relaunch): read the single small per-wine
        // snapshot from disk synchronously so frame zero renders the full sheet.
        guard let detail = Self.readDiskEntry(for: id) else { return nil }
        let cellars = latestCellars
        let entry = Entry(detail: detail, cellars: cellars)
        lock.withLock { state in
            state.entries[id] = entry
            state.order.removeAll { $0 == id }
            state.order.append(id)
            evictMemoryIfNeeded(&state)
        }
        return entry
    }

    /// Starts fetching the wine detail immediately if none is already in flight,
    /// overlapping the network call with the NavigationStack push transition.
    func prefetch(id: String) {
        _ = fetchTask(for: id, forceRefresh: false)
    }

    /// Returns the result of the current in-flight fetch (or starts a new one),
    /// persisting the fresh detail into memory and disk on success.
    func fetch(id: String, forceRefresh: Bool = false) async throws -> Entry {
        let task = fetchTask(for: id, forceRefresh: forceRefresh)
        return try await task.value
    }

    private func fetchTask(for id: String, forceRefresh: Bool) -> Task<Entry, Error> {
        lock.withLock { state in
            if !forceRefresh, let existing = state.inFlight[id] {
                return existing.task
            }
            let token = UUID()
            let task = Task<Entry, Error> { [self] in
                defer { clearInFlight(id: id, token: token) }
                let loaded = try await WineAPI.getDetail(id: id)
                store(loaded.detail, cellars: loaded.cellars)
                let resolvedCellars = loaded.cellars.isEmpty ? latestCellars : loaded.cellars
                return Entry(detail: loaded.detail, cellars: resolvedCellars)
            }
            state.inFlight[id] = (token, task)
            return task
        }
    }

    private func clearInFlight(id: String, token: UUID) {
        lock.withLock { state in
            if state.inFlight[id]?.token == token {
                state.inFlight.removeValue(forKey: id)
            }
        }
    }

    func store(_ detail: UserWineDetail, cellars: [CellarSummary]) {
        let (shouldPersistCellars, shouldPrune) = lock.withLock { state -> (Bool, Bool) in
            let changedCellars = !cellars.isEmpty && cellars != state.latestCellars
            if !cellars.isEmpty {
                state.latestCellars = cellars
                state.loadedCellarsFromDisk = true
            }
            let resolvedCellars = cellars.isEmpty ? state.latestCellars : cellars
            state.entries[detail.id] = Entry(detail: detail, cellars: resolvedCellars)
            state.order.removeAll { $0 == detail.id }
            state.order.append(detail.id)
            evictMemoryIfNeeded(&state)
            state.writesSincePrune += 1
            let prune = state.writesSincePrune >= 20
            if prune { state.writesSincePrune = 0 }
            return (changedCellars, prune)
        }
        let maxDisk = maxDiskEntries
        let cellarsSnapshot = cellarsSnapshot
        Task.detached(priority: .utility) {
            Self.writeDiskEntry(detail)
            if shouldPersistCellars { cellarsSnapshot.write(cellars) }
            if shouldPrune { Self.pruneDiskEntries(limit: maxDisk) }
        }
    }

    func updateDetail(_ detail: UserWineDetail) {
        lock.withLock { state in
            let cellars = state.entries[detail.id]?.cellars ?? state.latestCellars
            state.entries[detail.id] = Entry(detail: detail, cellars: cellars)
            state.order.removeAll { $0 == detail.id }
            state.order.append(detail.id)
            evictMemoryIfNeeded(&state)
        }
        Task.detached(priority: .utility) {
            Self.writeDiskEntry(detail)
        }
    }

    func updateCellars(_ cellars: [CellarSummary]) {
        guard !cellars.isEmpty else { return }
        let changed = lock.withLock { state -> Bool in
            let changed = cellars != state.latestCellars
            state.latestCellars = cellars
            state.loadedCellarsFromDisk = true
            return changed
        }
        if changed {
            let cellarsSnapshot = cellarsSnapshot
            Task.detached(priority: .utility) { cellarsSnapshot.write(cellars) }
        }
    }

    func remove(id: String) {
        lock.withLock { state in
            state.entries.removeValue(forKey: id)
            state.order.removeAll { $0 == id }
            state.inFlight.removeValue(forKey: id)
        }
        Task.detached(priority: .utility) {
            try? FileManager.default.removeItem(at: Self.fileURL(for: id))
        }
    }

    func clear() {
        lock.withLock { state in
            state.entries.removeAll()
            state.order.removeAll()
            state.latestCellars.removeAll()
            state.loadedCellarsFromDisk = false
            state.inFlight.values.forEach { $0.task.cancel() }
            state.inFlight.removeAll()
        }
        try? FileManager.default.removeItem(at: Self.folder)
        cellarsSnapshot.remove()
    }

    private func evictMemoryIfNeeded(_ state: inout State) {
        while state.order.count > maxEntries {
            let evicted = state.order.removeFirst()
            state.entries.removeValue(forKey: evicted)
        }
    }

    // MARK: - Disk storage

    private static func fileURL(for id: String) -> URL {
        let safe = String(id.unicodeScalars.map {
            CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_" ? Character($0) : "_"
        })
        return folder.appending(path: "\(safe).json")
    }

    private static func readDiskEntry(for id: String) -> UserWineDetail? {
        let url = fileURL(for: id)
        guard let data = try? Data(contentsOf: url),
              let stored = try? JSONDecoder().decode(DiskEntry.self, from: data),
              stored.version == diskVersion
        else { return nil }
        return stored.detail
    }

    private static func writeDiskEntry(_ detail: UserWineDetail) {
        guard let data = try? JSONEncoder().encode(DiskEntry(version: diskVersion, detail: detail))
        else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: fileURL(for: detail.id), options: .atomic)
    }

    private static func pruneDiskEntries(limit: Int) {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: .skipsHiddenFiles
        ), urls.count > limit else { return }
        let sorted = urls.sorted { a, b in
            let dateA = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let dateB = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return dateA < dateB
        }
        for url in sorted.prefix(urls.count - limit) {
            try? fm.removeItem(at: url)
        }
    }
}

/// Session-scoped memory cache for the static changelog entries so reopening
/// "Version & changelog" opens instantaneously.
enum ChangelogCache {
    private static let lock = OSAllocatedUnfairLock<[ChangelogVersion]?>(initialState: nil)

    static var entries: [ChangelogVersion]? {
        get { lock.withLock { $0 } }
        set { lock.withLock { $0 = newValue } }
    }

    static func clear() {
        lock.withLock { $0 = nil }
    }
}
