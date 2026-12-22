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
        selectedCellarId = CellarSelection.stored()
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
        didSet {
            guard oldValue != selectedCellarId else { return }
            CellarSelection.save(selectedCellarId)
            // The cellar's wines from its last visit show at once; without any, the
            // list empties rather than show another cellar's wines under its name.
            let cached = search.isEmpty ? cache.read() : nil
            withAnimation(cuvees.isEmpty ? nil : .smooth) {
                cuvees = cached?.cuvees ?? []
                knowsFreeSlots = cached?.isComplete ?? false
                rebuildCuveesPresentation()
            }
            cuveesHasMore = false
            browsed = cached.map { ($0.cuvees, !$0.isComplete) }
            filter = .all
            Task { await load() }
        }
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
                await load()
            }
        }
    }
    private var searchTask: Task<Void, Never>?

    private var isSearching: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// What the rails keep of the cellar; put aside while a search runs.
    var filter: CaveFilter = .all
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
    private(set) var mappedEvents: [JournalEventList.Event] = []

    private func rebuildCuveesPresentation() {
        let cellars = cellars
        cards = cuvees.map { CaveCuveeCard.Item(cuvee: $0, cellars: cellars) }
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

    private func rebuildHistoryPresentation() {
        mappedEvents = history.map { event in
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

    func load() async {
        generation += 1
        let requested = generation
        isLoadingMoreCuvees = false
        isLoadingMoreHistory = false
        cuveesLoadMoreFailed = false
        historyLoadMoreFailed = false
        isLoading = true
        error = nil
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let overview: CellarOverview
            do {
                overview = try await CellarAPI.overview(
                    limit: pageSize, cuveesLimit: cuveesPageSize, cellarId: selectedCellarId,
                    search: query.isEmpty ? nil : query
                )
            } catch let error as APIError where error.domainCode == "NOT_FOUND" && selectedCellarId != nil {
                // The cellar left on was deleted, or left behind with a household:
                // fall back on every cellar rather than on an error.
                guard requested == generation else { return }
                selectedCellarId = nil
                return
            }
            guard requested == generation else { return } // a more recent reload took over
            let (page, h) = (overview.cuvees, overview.history)
            cellars = overview.cellars
            WineDetailCache.shared.updateCellars(overview.cellars)
            // Over cards already on screen, the new ones slide into place and push the
            // others aside rather than the whole grid redrawing at once.
            withAnimation(cuvees.isEmpty && history.isEmpty ? nil : .smooth) {
                cuvees = page.cuvees
                cuveesHasMore = page.hasMore
                if query.isEmpty { rememberBrowsed() } else if browsed == nil { knowsFreeSlots = false }
                history = h.events
                historyHasMore = h.hasMore
                rebuildCuveesPresentation()
                rebuildHistoryPresentation()
            }
            historyCursor = h.endCursor
            // A search's answer is not what the cave opens on.
            if query.isEmpty {
                let snapshot = CellarSnapshot(
                    cuvees: Array(page.cuvees), history: h.events,
                    cellars: overview.cellars, cellarId: selectedCellarId,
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
            rebuildCuveesPresentation()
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
            rebuildHistoryPresentation()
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
