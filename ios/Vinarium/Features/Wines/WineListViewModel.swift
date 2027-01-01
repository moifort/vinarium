import Foundation
import SwiftUI

/// The list of drinks. The whole of them comes page by page, in the order asked of the
/// server; any narrower scope comes whole, and its kinds and its order are then worked out
/// here, without asking again.
///
/// It opens on the page it closed on: its `SnapshotCache` hands back the last visit's rows
/// from disk, and the server's answer moves them into place. Every scope, sort and kind
/// keeps its own snapshot.
@MainActor @Observable
final class WineListViewModel {
    init(opening: WineListFilters, client: WineListClient = .live, keepsSnapshots: Bool = true) {
        filters = opening
        self.client = client
        self.keepsSnapshots = keepsSnapshots
        wines = readSnapshot() ?? []
        groups = WineListContent.groups(of: wines, sort: opening.sort)
        // Rows from last time have nothing to wait for.
        isLoading = wines.isEmpty
    }

    /// The rows shown, in order.
    private(set) var wines: [Wine] = []
    /// Cut into sections, rebuilt only when the rows or their order change.
    private(set) var groups: [WineListContent.Group] = []
    /// True from the start, so that an empty list never shows before the first answer.
    private(set) var isLoading = true
    private(set) var hasMore = false
    private(set) var loadFailed = false
    /// The last page failed: the closing row goes rather than spin for ever, and a pull
    /// reloads the list.
    private(set) var loadMoreFailed = false

    var filters: WineListFilters {
        didSet {
            guard oldValue != filters else { return }
            if oldValue.scope == filters.scope, let whole { show(whole) } else { openList(after: oldValue) }
        }
    }

    private let client: WineListClient
    private let keepsSnapshots: Bool
    private let pageSize = 15
    /// The most the server returns at once.
    private let largestPage = 100
    /// Well below the page size, or the next page would load as soon as the first shows.
    private let prefetchThreshold = 5
    /// Every drink of the scope on screen, once the server has answered.
    private var whole: [Wine]?
    private var isLoadingMore = false
    private var reloadTask: Task<Void, Never>?
    private var inFlight: (generation: Int, task: Task<Void, Never>)?
    /// Apollo's requests cannot be cancelled: an answer to a list since left may come after
    /// the one to the list on screen. Each reload turns the earlier answers down.
    private var generation = 0

    /// Loads the first page. The rows on screen stay while it runs; a failure leaves them
    /// as they were and says nothing, and a pull tries again. A call made while the same
    /// list is already on its way waits for that answer.
    func load() async {
        await loadFirstPage(showsLoader: true)
    }

    /// Pull to refresh. Never raises the loader: on an empty list it would take the place of
    /// the scroll view being pulled, which, rebuilt still pulled down, would refresh again.
    func refresh() async {
        await loadFirstPage(showsLoader: false)
    }

    /// Asks again after a change without taking the rows away: the answer moves, inserts or
    /// removes them in place.
    func reloadInPlace() {
        reloadTask?.cancel()
        generation += 1
        isLoadingMore = false
        loadMoreFailed = false
        reloadTask = Task { await load() }
    }

    /// Another list: its rows from last time show at once. Without any, those on screen that
    /// belong to it stay until the answer.
    private func openList(after previous: WineListFilters) {
        whole = nil
        hasMore = false
        loadFailed = false
        isLoading = true
        display(readSnapshot() ?? (previous.scope == filters.scope ? matching(wines) : []))
        reloadInPlace()
    }

    private func loadFirstPage(showsLoader: Bool) async {
        if let inFlight, inFlight.generation == generation {
            await inFlight.task.value
            return
        }
        let task = Task { await fetchFirstPage(showsLoader: showsLoader) }
        inFlight = (generation, task)
        await task.value
        if inFlight?.task == task { inFlight = nil }
    }

    private func fetchFirstPage(showsLoader: Bool) async {
        let requested = generation
        if showsLoader { isLoading = true }
        loadFailed = false
        do {
            if filters.scope == .all {
                // As deep as the rows on screen: a change far down the list never shrinks it.
                let limit = min(max(pageSize, wines.count), largestPage)
                let page = try await client.page(filters.kind, filters.sort, limit, nil)
                guard requested == generation else { return }
                hasMore = page.hasMore
                loadMoreFailed = false
                display(page.items)
                saveSnapshot()
            } else {
                let fetched = try await client.whole(filters.scope)
                guard requested == generation else { return }
                whole = fetched
                hasMore = false
                show(fetched)
            }
        } catch is CancellationError {
            // Left for another list, or the request was cut short: a pull tries again.
            guard requested == generation else { return }
            loadFailed = true
        } catch {
            guard requested == generation else { return }
            _ = reportError(error)
            loadFailed = true
        }
        isLoading = false
    }

    /// Loads the next page and appends it to the rows.
    func loadMore() async {
        guard hasMore, !isLoadingMore, let last = wines.last else { return }
        let requested = generation
        isLoadingMore = true
        loadMoreFailed = false
        do {
            let page = try await client.page(filters.kind, filters.sort, pageSize, last.id)
            guard requested == generation else { return }
            // A cursor whose drink is gone starts again from the top: these rows follow
            // nothing on screen, and the list is asked again whole.
            let top = Set(wines.prefix(pageSize).map(\.id))
            guard !page.items.contains(where: { top.contains($0.id) }) else { return reloadInPlace() }
            let shown = Set(wines.map(\.id))
            wines.append(contentsOf: page.items.filter { !shown.contains($0.id) })
            hasMore = page.hasMore
            groups = WineListContent.groups(of: wines, sort: filters.sort)
        } catch is CancellationError {
            if requested == generation { isLoadingMore = false }
            return
        } catch {
            guard requested == generation else { return }
            loadMoreFailed = true
            _ = reportError(error)
        }
        isLoadingMore = false
    }

    /// Asks for the next page when a row close to the end shows.
    func prefetchIfNeeded(for wineId: String) {
        // A page that failed waits for a pull, not for the next scroll.
        guard hasMore, !isLoadingMore, !loadMoreFailed, let index = wines.firstIndex(where: { $0.id == wineId }) else { return }
        if wines.count - index <= prefetchThreshold {
            Task { await loadMore() }
        }
    }

    private func show(_ scope: [Wine]) {
        display(matching(scope))
        saveSnapshot()
    }

    /// The drinks of the kind asked, in the order asked.
    private func matching(_ wines: [Wine]) -> [Wine] {
        let kind = filters.kind
        return filters.sort.sorted(kind == nil ? wines : wines.filter { WinesShowcase.Kind($0) == kind })
    }

    private func display(_ rows: [Wine]) {
        withAnimation(wines.isEmpty ? nil : .smooth) {
            wines = rows
            groups = WineListContent.groups(of: rows, sort: filters.sort)
        }
    }

    // MARK: - Snapshot: the first page of each list. Bump the version whenever `Wine`
    // changes shape.

    private var snapshot: SnapshotCache<[Wine]> { SnapshotCache(filters.cacheKey, version: 4) }

    private func readSnapshot() -> [Wine]? { keepsSnapshots ? snapshot.read() : nil }

    private func saveSnapshot() {
        guard keepsSnapshots else { return }
        let (snapshot, page) = (snapshot, Array(wines.prefix(pageSize)))
        Task.detached { snapshot.write(page) }
    }
}
