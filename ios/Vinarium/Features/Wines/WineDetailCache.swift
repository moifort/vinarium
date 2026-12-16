import Foundation
import os

/// Bounded in-memory screen snapshot for recently opened wine detail pages.
/// Reopening a wine renders the full page immediately on frame zero while a
/// silent background refresh verifies freshness with the server. Cleared on
/// sign-out and updated or invalidated on every mutation.
final class WineDetailCache: @unchecked Sendable {
    static let shared = WineDetailCache()

    struct Entry: Sendable {
        let detail: UserWineDetail
        let cellars: [CellarSummary]
    }

    private struct State {
        var entries: [String: Entry] = [:]
        var order: [String] = []
        var latestCellars: [CellarSummary] = []
    }

    private let maxEntries = 40
    private let lock = OSAllocatedUnfairLock(initialState: State())

    private init() {}

    var latestCellars: [CellarSummary] {
        lock.withLock(\.latestCellars)
    }

    func entry(for id: String) -> Entry? {
        lock.withLock { state in
            guard let hit = state.entries[id] else { return nil }
            state.order.removeAll { $0 == id }
            state.order.append(id)
            return hit
        }
    }

    func store(_ detail: UserWineDetail, cellars: [CellarSummary]) {
        lock.withLock { state in
            if !cellars.isEmpty { state.latestCellars = cellars }
            let resolvedCellars = cellars.isEmpty ? state.latestCellars : cellars
            state.entries[detail.id] = Entry(detail: detail, cellars: resolvedCellars)
            state.order.removeAll { $0 == detail.id }
            state.order.append(detail.id)
            while state.order.count > maxEntries {
                let evicted = state.order.removeFirst()
                state.entries.removeValue(forKey: evicted)
            }
        }
    }

    func updateDetail(_ detail: UserWineDetail) {
        lock.withLock { state in
            let cellars = state.entries[detail.id]?.cellars ?? state.latestCellars
            state.entries[detail.id] = Entry(detail: detail, cellars: cellars)
            state.order.removeAll { $0 == detail.id }
            state.order.append(detail.id)
            while state.order.count > maxEntries {
                let evicted = state.order.removeFirst()
                state.entries.removeValue(forKey: evicted)
            }
        }
    }

    func updateCellars(_ cellars: [CellarSummary]) {
        guard !cellars.isEmpty else { return }
        lock.withLock { $0.latestCellars = cellars }
    }

    func remove(id: String) {
        lock.withLock { state in
            state.entries.removeValue(forKey: id)
            state.order.removeAll { $0 == id }
        }
    }

    func clear() {
        lock.withLock { state in
            state.entries.removeAll()
            state.order.removeAll()
            state.latestCellars.removeAll()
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
