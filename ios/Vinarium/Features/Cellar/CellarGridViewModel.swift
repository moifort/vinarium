import Foundation
import SwiftUI

enum CellarDisplayMode: String, CaseIterable, Identifiable {
    case cave = "Cave"
    case journal = "Journal"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .cave: "cabinet"
        case .journal: "clock"
        }
    }

    var label: String {
        switch self {
        case .cave: String(localized: "Cave")
        case .journal: String(localized: "Journal")
        }
    }

    var title: String {
        switch self {
        case .cave: String(localized: "Caves")
        case .journal: String(localized: "Journal")
        }
    }

    var subtitle: String {
        switch self {
        case .cave: String(localized: "Vos bouteilles en cave")
        case .journal: String(localized: "Historique des entrées et sorties")
        }
    }
}

/// The cellar tab: one card per wine across the household's cellars, or in one of
/// them, and the journal of what came in and out. It opens on what it showed last
/// time: its `SnapshotCache` hands the first page of each back from disk before
/// anything is asked of the network, and the first fetch replaces it silently instead
/// of behind a loader. Every cellar, and all of them together, keep their own
/// snapshot, so switching never empties the list either.
@MainActor @Observable
final class CellarGridViewModel {
    init() {
        scope = CellarSelection.stored()
        if let snapshot = cache.read() {
            cuvees = snapshot.cuvees
            history = snapshot.history
            cellars = snapshot.cellars
            knowsFreeSlots = snapshot.isComplete
            browsed = (snapshot.cuvees, !snapshot.isComplete)
            rebuildCuveesPresentation()
            rebuildHistoryPresentation()
        }
    }

    /// Every cellar of the household.
    private(set) var cellars: [CellarSummary] = []
    /// The cellar on screen, nil for all of them. Switching reloads the wines.
    var selectedCellarId: String? {
        get { scope }
        set { if newValue != scope { show(newValue) } }
    }
    private var scope: String?

    private func show(_ cellarId: String?) {
        // The new scope loads immediately, including any query still being typed.
        // Invalidate the previous scope before its response can win the next turn.
        searchTask?.cancel()
        generation += 1
        CellarSelection.save(cellarId)
        // The cellar and its wines change in one transaction: a cellar set ahead of its
        // wines was drawn for a frame with the previous one's, as "Cave vide".
        withAnimation(.smooth) {
            movesForward = stripIndex(cellarId) > stripIndex(scope)
            scope = cellarId
            // The cellar's wines from its last visit show at once; without any, the
            // list empties rather than show another cellar's wines under its name.
            let cached = search.isEmpty ? cache.read() : nil
            cuvees = cached?.cuvees ?? []
            cuveesHasMore = false
            knowsFreeSlots = cached?.isComplete ?? false
            browsed = cached.map { ($0.cuvees, !$0.isComplete) }
            filter = .all
            // Set before the load starts: until then an empty list would read "Cave vide".
            isLoading = true
            error = nil
            rebuildCuveesPresentation()
        }
        let isKnownCellar = cellarId == nil || cellars.contains { $0.id == cellarId }
        Task { await load(includeOverview: cellars.isEmpty || !isKnownCellar) }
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

    /// The one cellar the cave shows, chosen or the household's only one; nil across them
    /// all, and in the journal, which spans them.
    var shownCellar: CellarSummary? {
        guard displayMode == .cave else { return nil }
        return cellars.count == 1 ? cellars[0] : selectedCellar
    }

    /// What is typed in the cave's search field; the wines reload a moment after the
    /// last key.
    var search = "" {
        didSet {
            guard oldValue != search else { return }
            searchTask?.cancel()
            // The rails left for the search come back at once when it is cleared, with the
            // filter they had: its results are not the cellar's whole content.
            if !isSearching, let browsed {
                generation += 1
                cuvees = browsed.cuvees
                cuveesHasMore = browsed.hasMore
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

    /// What the rails keep of the cellar; put aside while a search runs.
    var filter: CaveFilter = .all {
        didSet {
            guard oldValue != filter else { return }
            rebuildRails()
        }
    }
    /// Every wine of the cellar shown is loaded, so what no bottle fills is free.
    private(set) var knowsFreeSlots = false
    /// The cellar as last read without a search.
    private var browsed: (cuvees: [CellarCuvee], hasMore: Bool)?

    /// One cellar on screen, chosen or the household's only one.
    private var isSingleCellar: Bool { selectedCellarId != nil || cellars.count <= 1 }

    /// A single cellar is read whole, in the server's largest page: its free slots are
    /// only known once every bottle is.
    private var cuveesPageSize: Int { isSingleCellar ? 200 : pageSize }

    private(set) var cuvees: [CellarCuvee] = []
    private(set) var cuveesHasMore = false
    private(set) var isLoadingMoreCuvees = false
    private(set) var cuveesLoadMoreFailed = false
    var history: [HistoryEvent] = []
    var historyHasMore = false
    /// Where the next journal page starts: right after the last event read.
    private var historyCursor: String?
    var isLoadingMoreHistory = false
    private(set) var historyLoadMoreFailed = false
    var displayMode: CellarDisplayMode = .cave
    var isLoading = false
    var error: String?

    /// The first page of wines and of the journal on disk, one file per cellar and one
    /// for all of them. Bump the version whenever `CellarCuvee`, `Wine` or
    /// `HistoryEvent` changes shape.
    private var cache: SnapshotCache<CellarSnapshot> {
        SnapshotCache("cellar-\(selectedCellarId ?? "all")", version: 6)
    }

    private let pageSize = 20
    private let prefetchThreshold = 6
    // Stale-result token: a load() (pull-to-refresh, a search, return from a scan)
    // invalidates the loadMore calls still in flight, otherwise their late response
    // would append duplicates to the freshly reloaded lists.
    private var generation = 0

    private(set) var cards: [CaveCuveeCard.Item] = []
    private(set) var rails = CellarPage.Rails.empty
    private(set) var mappedEvents: [JournalEventList.Event] = []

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
            filter: filter,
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

    private func mapEvents(_ items: [HistoryEvent]) -> [JournalEventList.Event] {
        items.map { event in
            .init(
                id: event.id,
                date: event.date,
                isEntry: event.type == .entry,
                wineId: event.wineId,
                title: event.wineName,
                position: event.place,
                memberName: event.memberName,
                producer: ProducerOverline.text(for: event.producer, name: event.wineName)
            )
        }
    }

    private func rebuildHistoryPresentation() {
        mappedEvents = mapEvents(history)
    }

    func load(includeOverview: Bool = true) async {
        generation += 1
        let requested = generation
        isLoadingMoreCuvees = false
        isLoadingMoreHistory = false
        cuveesLoadMoreFailed = false
        historyLoadMoreFailed = false
        isLoading = true
        error = nil
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let fetchOverview = includeOverview && query.isEmpty
        do {
            let page: CuveesPage
            let fetchedCellars: [CellarSummary]
            let fetchedHistory: HistoryPage?
            do {
                if fetchOverview {
                    let overview = try await CellarAPI.overview(
                        limit: pageSize, cuveesLimit: cuveesPageSize, cellarId: selectedCellarId,
                        search: nil
                    )
                    page = overview.cuvees
                    fetchedCellars = overview.cellars
                    fetchedHistory = overview.history
                } else {
                    page = try await CellarAPI.getCuvees(
                        limit: cuveesPageSize, after: nil, cellarId: selectedCellarId,
                        search: query.isEmpty ? nil : query
                    )
                    fetchedCellars = cellars
                    fetchedHistory = nil
                }
            } catch let error as APIError where error.domainCode == "NOT_FOUND" && selectedCellarId != nil {
                // The cellar left on was deleted, or left behind with a household:
                // fall back on every cellar rather than on an error.
                guard requested == generation else { return }
                selectedCellarId = nil
                return
            }
            guard requested == generation else { return } // a more recent reload took over
            if fetchOverview {
                WineDetailCache.shared.updateCellars(fetchedCellars)
            }

            let newCards = mapCards(page.cuvees, cellars: fetchedCellars)
            let newKnowsFreeSlots = query.isEmpty ? !page.hasMore : (browsed == nil ? false : knowsFreeSlots)
            let cuveesChanged = newCards != cards
                || page.hasMore != cuveesHasMore
                || fetchedCellars != cellars
                || newKnowsFreeSlots != knowsFreeSlots

            let newMappedEvents = fetchedHistory.map { mapEvents($0.events) }
            let historyChanged = if let fetchedHistory, let newMappedEvents {
                newMappedEvents != mappedEvents || fetchedHistory.hasMore != historyHasMore
            } else {
                false
            }

            // Skip animated SwiftUI diffs and rail rebuilds when the server answer matches
            // what is already on screen (e.g. a fresh launch whose disk snapshot is current).
            if cuveesChanged || historyChanged {
                let animate = !(cuvees.isEmpty && history.isEmpty)
                withAnimation(animate ? .smooth : nil) {
                    if fetchedCellars != cellars { cellars = fetchedCellars }
                    if cuveesChanged {
                        cuvees = page.cuvees
                        cuveesHasMore = page.hasMore
                        if query.isEmpty { rememberBrowsed() } else if browsed == nil { knowsFreeSlots = false }
                        cards = newCards
                        rebuildRails()
                    }
                    if let fetchedHistory, let newMappedEvents, historyChanged {
                        history = fetchedHistory.events
                        historyHasMore = fetchedHistory.hasMore
                        mappedEvents = newMappedEvents
                    }
                }
            } else {
                cuvees = page.cuvees
                if query.isEmpty { rememberBrowsed() }
                if let fetchedHistory { history = fetchedHistory.events }
            }
            if let fetchedHistory { historyCursor = fetchedHistory.endCursor }
            // A search's answer is not what the cave opens on.
            if query.isEmpty {
                let snapshot = CellarSnapshot(
                    cuvees: Array(page.cuvees), history: fetchedHistory?.events ?? history,
                    cellars: fetchedCellars, cellarId: selectedCellarId,
                    isComplete: !page.hasMore
                )
                let cache = cache
                Task.detached { cache.write(snapshot) }
                if isSingleCellar, page.hasMore {
                    Task { await completeCuvees(requested) }
                }
            }
        } catch {
            guard requested == generation else { return }
            self.error = reportError(error)
        }
        isLoading = false
    }

    /// Loads the next page of wines and appends it to the grid.
    func loadMoreCuvees() async {
        guard cuveesHasMore, !isLoadingMoreCuvees, let last = cuvees.last else { return }
        let requested = generation
        isLoadingMoreCuvees = true
        cuveesLoadMoreFailed = false
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let page = try await CellarAPI.getCuvees(
                limit: cuveesPageSize, after: last.key, cellarId: selectedCellarId,
                search: query.isEmpty ? nil : query
            )
            guard requested == generation else { return } // the list was reloaded in the meantime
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
        browsed = (cuvees, cuveesHasMore)
        knowsFreeSlots = !cuveesHasMore
    }

    /// The rest of a cellar too large for one page, for its free slots.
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

    /// Loads the next page of the journal and appends it to the history.
    func loadMoreHistory() async {
        guard historyHasMore, !isLoadingMoreHistory else { return }
        let requested = generation
        isLoadingMoreHistory = true
        historyLoadMoreFailed = false
        do {
            let page = try await CellarAPI.getHistory(limit: pageSize, after: historyCursor)
            guard requested == generation else { return } // the list was reloaded in the meantime
            history.append(contentsOf: page.events)
            historyHasMore = page.hasMore
            historyCursor = page.endCursor
            mappedEvents.append(contentsOf: mapEvents(page.events))
        } catch {
            guard requested == generation else { return }
            historyLoadMoreFailed = true
            _ = reportError(error)
        }
        isLoadingMoreHistory = false
    }

    /// Triggers the next load when an event close to the end appears.
    func prefetchHistoryIfNeeded(for eventId: String) {
        guard historyHasMore, !isLoadingMoreHistory else { return }
        guard let index = history.firstIndex(where: { $0.id == eventId }) else { return }
        if history.count - index <= prefetchThreshold {
            Task { await loadMoreHistory() }
        }
    }
}
