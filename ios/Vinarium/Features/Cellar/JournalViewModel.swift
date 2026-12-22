import Foundation
import Observation

@MainActor @Observable
final class JournalViewModel {
    typealias Fetch = @MainActor (Int, String?) async throws -> HistoryPage

    private let fetch: Fetch
    private var events: [JournalMovement] = []
    private var generation = 0
    private(set) var days: [JournalDay] = []
    private(set) var cursor: String?
    private(set) var loading = false
    private(set) var failed = false
    private var retryReload = false
    private(set) var loaded = false

    convenience init(fetch: @escaping Fetch = CellarAPI.getHistory) {
        self.init(fetch: fetch, legacy: CellarAPI.getLegacyHistory)
    }

    init(fetch: @escaping Fetch, legacy: @escaping Fetch) {
        // Remember the server's capability only for this presentation. Reopening
        // the journal tries the current schema again after a deployment.
        var useLegacy = false
        self.fetch = { limit, cursor in
            if !useLegacy {
                do {
                    return try await fetch(limit, cursor)
                } catch where CellarAPI.missingJournalCellarID(error) {
                    useLegacy = true
                }
            }
            return try await legacy(limit, cursor)
        }
    }

    func visibleDays(_ filter: JournalFilter) -> [JournalDay] {
        guard filter != .all else { return days }
        return days.compactMap { day in
            let rows = day.rows.filter { filter.accepts($0.wine) }
            return rows.isEmpty ? nil : JournalDay(id: day.id, rows: rows)
        }
    }

    func reload() async { await load(replacing: true) }

    func retry() async { await load(replacing: retryReload) }

    func more() async {
        guard !loading, cursor != nil else { return }
        await load(replacing: false)
    }

    private func load(replacing: Bool) async {
        generation += 1
        let request = generation
        loading = true
        failed = false
        defer { if request == generation { loading = false } }
        var buffer = replacing ? [] : events
        var next = replacing ? nil : cursor
        let depth = replacing ? events.count : 0
        do {
            repeat {
                let page = try await fetch(min(100, max(40, depth - buffer.count)), next)
                guard !Task.isCancelled, generation == request else { return }
                if page.hasMore, page.endCursor == nil || page.endCursor == next {
                    throw URLError(.cannotParseResponse)
                }
                // A deleted cursor can make the server restart at the newest event.
                // Refresh instead of appending the same bottles for a second time.
                if let latest = page.events.first?.wine, let tail = buffer.last?.wine,
                   latest.date > tail.date || (latest.date == tail.date && buffer.contains(where: {
                       $0.wine.date == latest.date && $0.wine.wineId == latest.wineId && $0.wine.type == latest.type
                   })) {
                    retryReload = true
                    failed = true
                    return
                }
                next = page.hasMore ? page.endCursor : nil
                buffer.append(contentsOf: page.events)
            } while next != nil && buffer.count < depth

            // Do not publish a partial day's counts. The next cursor is requested
            // when the tail becomes visible, even if the current filter has no rows.
            var completed = JournalDay.group(buffer)
            if next != nil, !completed.isEmpty { completed.removeLast() }
            days = completed
            events = buffer
            cursor = next
            loaded = true
        } catch {
            guard !Task.isCancelled, generation == request else { return }
            retryReload = replacing
            failed = true
            _ = reportError(error)
        }
    }
}
