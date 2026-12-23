import Foundation
import SwiftUI

/// The first page of bottles is cached per cellar. The journal loads separately.
@MainActor @Observable
final class CellarGridViewModel {
    typealias FetchPage = @MainActor (Int, String?, String?, String?) async throws -> CuveesPage

    init(preview: CellarSnapshot? = nil, fetchPage: @escaping FetchPage = CellarAPI.getCuvees) {
        self.fetchPage = fetchPage
        isPreview = preview != nil
        scope = isPreview ? preview?.cellarId : CellarSelection.stored()
        if let snapshot = preview ?? cache.read() {
            cuvees = snapshot.cuvees
            cellars = snapshot.cellars
            cuveesHasMore = !snapshot.isComplete
            rememberBrowsed()
            rebuildCuveesPresentation()
        }
    }

    private let isPreview: Bool
    private let fetchPage: FetchPage

    /// A known empty cellar is a valid result, including after a failed refresh.
    var hasContent: Bool { !cuvees.isEmpty || (!isSearching && browsed != nil) }

    /// Every cellar of the household.
    private(set) var cellars: [CellarSummary] = []
    /// The cellar on screen, nil for all of them. Switching reloads the wines.
    var selectedCellarId: String? {
        get { scope }
        set { if newValue != scope { show(newValue) } }
    }
    private var scope: String?

    private func show(_ cellarId: String?, reset: Bool = false) {
        // The new scope loads immediately, including any query still being typed.
        // Invalidate the previous scope before its response can win the next turn.
        searchTask?.cancel()
        generation += 1
        let requested = generation
        if !isPreview { CellarSelection.save(cellarId) }
        // The cellar and its wines change in one transaction: a cellar set ahead of its
        // wines was drawn for a frame with the previous one's, as "Cave vide".
        withAnimation(.smooth) {
            movesForward = stripIndex(cellarId) > stripIndex(scope)
            scope = cellarId
            // Disk only has page one. Once visited, restore the entire loaded
            // prefix so the rail layout is correct on the first frame back.
            if reset {
                visits.removeAll()
                cellars = []
            } else if browsed == nil, !isPreview, !isSearching,
                      let snapshot = cache.read(), snapshot.cellarId == scope,
                      Set(snapshot.cellars.map(\.id)) == Set(cellars.map(\.id)) {
                visits[scope] = CuveesPage(cuvees: snapshot.cuvees, hasMore: !snapshot.isComplete)
            }
            let cached = isSearching ? nil : browsed
            cuvees = cached?.cuvees ?? []
            cuveesHasMore = cached?.hasMore ?? false
            knowsFreeSlots = cached?.hasMore == false
            // Set before the load starts: until then an empty list would read "Cave vide".
            isLoading = true
            error = nil
            rebuildCuveesPresentation()
        }
        let isKnownCellar = cellarId == nil || cellars.contains { $0.id == cellarId }
        Task {
            guard generation == requested else { return }
            await load(includeOverview: cellars.isEmpty || !isKnownCellar)
        }
    }

    /// The cellar on screen comes after the one left, in the order of the strip.
    private(set) var movesForward = true

    /// Where the strip shows a cellar: all of them first, a cellar just created last.
    private func stripIndex(_ id: String?) -> Int {
        guard let id else { return -1 }
        return cellars.firstIndex { $0.id == id } ?? cellars.count
    }

    var selectedCellar: CellarSummary? {
        cellars.first { $0.id == selectedCellarId }
    }

    /// The selected cellar, or the household’s only cellar. Nil when browsing all cellars.
    var shownCellar: CellarSummary? {
        return cellars.count == 1 ? cellars[0] : selectedCellar
    }

    /// What is typed in the cave's search field; the wines reload a moment after the
    /// last key.
    var search = "" {
        didSet {
            guard oldValue != search else { return }
            searchTask?.cancel()
            // The previous query cannot publish during the debounce window.
            generation += 1
            isLoading = true
            // The rails left for the search come back at once when it is cleared, as
            // they were: its results are not the cellar's whole content.
            if !isSearching, let browsed {
                cuvees = browsed.cuvees
                cuveesHasMore = browsed.hasMore
                knowsFreeSlots = !browsed.hasMore
                rebuildCuveesPresentation()
            }
            searchTask = Task {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                await load(includeOverview: false)
            }
        }
    }
    private var searchTask: Task<Void, Never>?

    private var isSearching: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Only the free slots stay on the rails, in every cellar until it is turned off; put
    /// aside while a search runs.
    var freeOnly = false {
        didSet {
            guard oldValue != freeOnly else { return }
            rebuildRails()
            guard freeOnly, !isSearching, !isLoading else { return }
            let requested = generation
            Task { await completeCuvees(requested) }
        }
    }
    /// Every wine of the cellar shown is loaded, so what no bottle fills is free.
    private(set) var knowsFreeSlots = false
    /// Unfiltered results for this session, including empty cellars and nil (all).
    private var visits: [String?: CuveesPage] = [:]
    private var browsed: CuveesPage? { visits[scope] }

    /// One cellar on screen, chosen or the household's only one.
    private var isSingleCellar: Bool { selectedCellarId != nil || cellars.count <= 1 }

    /// The cave is read whole, in the server's largest page. The server orders by name and
    /// the rails by slot, so a shorter page opens on some of the bottles then reorders
    /// every rail; and free slots are only known once every bottle is. A search across the
    /// cellars is a plain list, read page by page.
    private var cuveesPageSize: Int { isSingleCellar || !isSearching ? 200 : pageSize }

    private(set) var cuvees: [CellarCuvee] = []
    private(set) var cuveesHasMore = false
    private(set) var isLoadingMoreCuvees = false
    private(set) var cuveesLoadMoreFailed = false
    private(set) var isLoading = true
    var error: String?

    private var cache: SnapshotCache<CellarSnapshot> {
        SnapshotCache("cellar-\(selectedCellarId ?? "all")", version: 7)
    }

    private let pageSize = 20
    private let prefetchThreshold = 6
    // Stale-result token: a load() (pull-to-refresh, a search, return from a scan)
    // invalidates the loadMore calls still in flight, otherwise their late response
    // would append duplicates to the freshly reloaded lists.
    private var generation = 0

    private(set) var cards: [CaveCuveeCard.Item] = []
    private(set) var rails = CellarPage.Rails.empty

    private func mapCards(_ items: [CellarCuvee], cellars: [CellarSummary]) -> [CaveCuveeCard.Item] {
        let year = Calendar.current.component(.year, from: .now)
        return items.map { CaveCuveeCard.Item(cuvee: $0, cellars: cellars, year: year) }
    }

    private func rebuildCuveesPresentation() {
        cards = mapCards(cuvees, cellars: cellars)
        rebuildRails()
    }

    private func rebuildRails() {
        rails = CellarPage.Rails.build(
            cards: cards,
            cellars: cellars,
            selectedCellarId: selectedCellarId,
            freeOnly: freeOnly,
            knowsFreeSlots: knowsFreeSlots
        )
    }

    /// The wine behind a card, for the sheets that take a bottle out of the cellar.
    func rowItem(for wineId: String) -> CellarRowItem? {
        guard let cuvee = cuvees.first(where: { $0.wine.id == wineId }) else { return nil }
        let wine = cuvee.wine
        let slot = cuvee.slots.first { $0.beverageId == wine.id }
        return CellarRowItem(
            id: wine.id, name: wine.name, producer: wine.listDomain,
            beverageType: wine.beverageType, color: wine.color, vintage: wine.vintage,
            position: slot.map { "\($0.rowLabel)\($0.colLabel)" } ?? "", ownerName: nil
        )
    }

    /// The bottle a card opens, as the wine's sheet shows it before it answers.
    func preview(for wineId: String) -> WineSheetPreview? {
        cuvees.first { $0.slots.contains { $0.beverageId == wineId } }.map { cuvee in
            var preview = WineSheetPreview(cuvee: cuvee)
            if cuvee.wine.id != wineId {
                // Another bottle of the wine, opened from the reserve's map.
                let slot = cuvee.slots.first { $0.beverageId == wineId }
                preview = WineSheetPreview(cuvee: CellarCuvee(
                    key: cuvee.key, wine: cuvee.wine, slots: slot.map { [$0] } ?? []
                ))
            }
            return preview
        }
    }

    func load(
        includeOverview: Bool = true,
        fetch: (Int, String?, String?) async throws -> CellarOverview = CellarAPI.overview
    ) async {
        generation += 1
        let requested = generation
        defer { if generation == requested { isLoading = false } }
        isLoadingMoreCuvees = false
        cuveesLoadMoreFailed = false
        isLoading = true
        error = nil
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let fetchOverview = includeOverview && query.isEmpty
        // Refresh the depth already on screen before replacing any rows. Only the
        // opening page is persisted, irrespective of how far the person scrolled.
        let depth = query.isEmpty ? browsed?.cuvees.count ?? 0 : 0
        let limit = min(200, max(cuveesPageSize, depth))
        do {
            var page: CuveesPage
            let fetchedCellars: [CellarSummary]
            do {
                if fetchOverview {
                    let overview = try await fetch(limit, selectedCellarId, nil)
                    page = overview.cuvees
                    fetchedCellars = overview.cellars
                } else {
                    page = try await fetchPage(limit, nil, selectedCellarId, query.isEmpty ? nil : query)
                    fetchedCellars = cellars
                }
            } catch let error as APIError where error.domainCode == "NOT_FOUND" && selectedCellarId != nil {
                // The cellar left on was deleted, or left behind with a household:
                // fall back on every cellar rather than on an error.
                guard requested == generation, !Task.isCancelled else { return }
                search = ""
                show(nil, reset: true)
                return
            }
            guard requested == generation, !Task.isCancelled else { return }
            while page.hasMore, page.cuvees.count < depth, let cursor = page.cuvees.last?.key {
                let remaining = min(200, depth - page.cuvees.count)
                let more = try await fetchPage(remaining, cursor, selectedCellarId, nil)
                guard requested == generation, !Task.isCancelled else { return }
                guard more.canAppend(to: page.cuvees) else {
                    cuveesLoadMoreFailed = true
                    return
                }
                page = CuveesPage(cuvees: page.cuvees + more.cuvees, hasMore: more.hasMore)
            }
            if fetchOverview {
                // A household change or a removed cellar invalidates the combined view.
                let currentIDs = Set(fetchedCellars.map(\.id))
                if currentIDs != Set(cellars.map(\.id)) {
                    visits = visits.filter { id, _ in id.map(currentIDs.contains) == true }
                }
                if !isPreview { WineDetailCache.shared.updateCellars(fetchedCellars) }
            }

            let newCards = mapCards(page.cuvees, cellars: fetchedCellars)
            let newKnowsFreeSlots = query.isEmpty ? !page.hasMore : (browsed == nil ? false : knowsFreeSlots)
            let cuveesChanged = newCards != cards
                || page.hasMore != cuveesHasMore
                || fetchedCellars != cellars
                || newKnowsFreeSlots != knowsFreeSlots

            // Skip animated SwiftUI diffs and rail rebuilds when the server answer matches
            // what is already on screen (e.g. a fresh launch whose disk snapshot is current).
            if cuveesChanged {
                let animate = hasContent
                var transaction = Transaction(animation: animate ? .smooth(duration: 0.3) : nil)
                transaction.isCellarRefresh = animate
                withTransaction(transaction) {
                    if fetchedCellars != cellars { cellars = fetchedCellars }
                    cuvees = page.cuvees
                    cuveesHasMore = page.hasMore
                    if query.isEmpty { rememberBrowsed() } else if browsed == nil { knowsFreeSlots = false }
                    cards = newCards
                    rebuildRails()
                }
            } else {
                cuvees = page.cuvees
                if query.isEmpty { rememberBrowsed() }
            }
            // A search's answer is not what the cave opens on.
            if query.isEmpty, !isPreview {
                let snapshot = CellarSnapshot(
                    cuvees: Array(page.cuvees.prefix(cuveesPageSize)),
                    cellars: fetchedCellars, cellarId: selectedCellarId,
                    isComplete: !page.hasMore && page.cuvees.count <= cuveesPageSize
                )
                let cache = cache
                Task.detached { cache.write(snapshot) }
                if isSingleCellar || freeOnly, page.hasMore {
                    Task { await completeCuvees(requested) }
                }
            }
        } catch {
            guard requested == generation, !Task.isCancelled else { return }
            self.error = reportError(error)
        }
    }

    /// Loads the next page of wines and appends it to the grid.
    func loadMoreCuvees() async {
        guard !isLoading, cuveesHasMore, !isLoadingMoreCuvees, let last = cuvees.last else { return }
        let requested = generation
        isLoadingMoreCuvees = true
        cuveesLoadMoreFailed = false
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let page = try await fetchPage(cuveesPageSize, last.key, selectedCellarId, query.isEmpty ? nil : query)
            guard requested == generation else { return } // the list was reloaded in the meantime
            guard page.canAppend(to: cuvees) else {
                cuveesLoadMoreFailed = true
                isLoadingMoreCuvees = false
                return
            }
            cuvees.append(contentsOf: page.cuvees)
            cuveesHasMore = page.hasMore
            if query.isEmpty { rememberBrowsed() }
            cards.append(contentsOf: mapCards(page.cuvees, cellars: cellars))
            rebuildRails()
        } catch {
            guard requested == generation else { return }
            cuveesLoadMoreFailed = true
            _ = reportError(error)
        }
        isLoadingMoreCuvees = false
    }

    private func rememberBrowsed() {
        visits[scope] = CuveesPage(cuvees: cuvees, hasMore: cuveesHasMore)
        knowsFreeSlots = !cuveesHasMore
    }

    /// The rest of what one page cannot hold, for its free slots.
    private func completeCuvees(_ requested: Int) async {
        while requested == generation, cuveesHasMore, !cuveesLoadMoreFailed {
            if isLoadingMoreCuvees {
                try? await Task.sleep(for: .milliseconds(200))
            } else {
                await loadMoreCuvees()
            }
        }
    }

    /// Triggers the next load when a card close to the end appears.
    func prefetchCuveesIfNeeded(for key: String) {
        guard cuveesHasMore, !isLoadingMoreCuvees else { return }
        guard let index = cuvees.firstIndex(where: { $0.key == key }) else { return }
        if cuvees.count - index <= prefetchThreshold {
            Task { await loadMoreCuvees() }
        }
    }
}

private extension CuveesPage {
    /// A removed cursor makes the server restart at the beginning. Keep the
    /// previous rows rather than duplicate keys or loop without advancing.
    func canAppend(to previous: [CellarCuvee]) -> Bool {
        (!hasMore || !cuvees.isEmpty) && Set(previous.map(\.key)).isDisjoint(with: cuvees.map(\.key))
    }
}
