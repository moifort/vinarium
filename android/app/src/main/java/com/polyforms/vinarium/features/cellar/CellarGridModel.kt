package com.polyforms.vinarium.features.cellar

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.features.wines.WineDetailCache
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.SnapshotCache
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.reportError
import java.time.Year
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.serializer

/**
 * The cave tab: every wine of the cellar shown, or of all of them. It opens on last session's bottles,
 * read from disk, and the server's answer replaces them. The journal loads separately
 * (`CellarGridViewModel.swift`).
 */
class CellarGridModel(
    private val scope: CoroutineScope,
    private val client: CellarClient = CellarClient.live,
    preview: CellarSnapshot? = null,
) {
    private val isPreview = preview != null

    /** The cellar on screen, null for all of them. */
    var selectedID by mutableStateOf(if (preview != null) preview.cellarID else CellarSelection.stored())
        private set

    /** Every cellar of the household. */
    var cellars by mutableStateOf(emptyList<CellarSummary>())
        private set
    private var cuvees = emptyList<CellarCuvee>()
    var cards by mutableStateOf(emptyList<CaveCard>())
        private set
    var rails by mutableStateOf(CaveRails())
        private set
    var hasMore by mutableStateOf(false)
        private set
    private var isLoadingMore = false
    var loadMoreFailed by mutableStateOf(false)
        private set
    var isLoading by mutableStateOf(true)
        private set
    var loadFailed by mutableStateOf(false)
        private set

    /** Every wine of the cellar shown is loaded, so what no bottle fills is free. */
    var knowsFreeSlots by mutableStateOf(false)
        private set

    /** The cellar on screen comes after the one left, in the order of the strip. */
    var movesForward by mutableStateOf(true)
        private set

    /** The tags and text of the cave's search field, answered from the bottles loaded. It stays from one cellar to the next. */
    var search by mutableStateOf(CaveSearch())
        private set

    /** Only the free slots stay on the rails, in every cellar until it is turned off; put aside while a search runs. */
    var freeOnly by mutableStateOf(false)
        private set

    /** Unfiltered results for this session, including empty cellars and null (all of them). */
    private val visits = mutableMapOf<String?, CuveesPage>()
    private var visited by mutableStateOf(emptySet<String?>())

    /** Once a search began, each cellar is read whole: a bottle not loaded cannot be found. */
    private var hasSearched = false

    /** An answer from a cellar left, or from before a reload, is void. */
    private var generation = 0

    /** A known empty cellar is a valid result, including after a failed refresh. */
    val hasContent: Boolean get() = cards.isNotEmpty() || selectedID in visited

    /** The selected cellar, or the household's only cellar. Null when browsing all cellars. */
    val shownCellar: CellarSummary? get() = cellars.singleOrNull() ?: cellars.firstOrNull { it.id == selectedID }

    /** One cellar on screen, chosen or the household's only one. */
    private val isSingleCellar get() = selectedID != null || cellars.size <= 1
    private val cache get() = SnapshotCache("cellar-${selectedID ?: "all"}", 1, CellarSnapshot.serializer())

    init {
        (preview ?: cache.read())?.let { snapshot ->
            cellars = snapshot.cellars
            show(CuveesPage(snapshot.cuvees, !snapshot.isComplete))
        }
    }

    /** Switching reloads the wines. */
    fun select(cellarID: String?) {
        if (cellarID != selectedID) open(cellarID)
    }

    /**
     * Opens the cave as the home asked, without a search left from an earlier visit. Only for a tab about
     * to be entered: that visit loads by itself, so nothing is asked here.
     */
    fun open(opening: CaveOpening) {
        find(CaveSearch())
        if (opening.cellarID != selectedID) open(opening.cellarID, loads = false)
        // Before the filter, which would otherwise fetch the rest of a page about to be reloaded.
        isLoading = true
        showFreeOnly(opening.freeOnly)
    }

    private fun open(cellarID: String?, reset: Boolean = false, loads: Boolean = true) {
        // The previous cellar's answer is void before it can win the next turn.
        generation += 1
        val asked = generation
        if (!isPreview) CellarSelection.save(cellarID)
        movesForward = stripIndex(cellarID) > stripIndex(selectedID)
        selectedID = cellarID
        if (reset) {
            visits.clear()
            cellars = emptyList()
        } else if (cellarID !in visits && !isPreview) {
            // Disk only has page one: once visited, the whole of what was loaded comes back.
            cache.read()?.takeIf { it.cellarID == cellarID && it.cellars.ids == cellars.ids }?.let { visits[cellarID] = CuveesPage(it.cuvees, !it.isComplete) }
        }
        visited = visits.keys.toSet()
        // Set before the load starts: until then an empty list would read "Cave vide".
        isLoading = true
        loadFailed = false
        val known = visits[cellarID]
        if (known != null) show(known) else {
            cuvees = emptyList()
            cards = emptyList()
            hasMore = false
            knowsFreeSlots = false
            rebuild()
        }
        if (!loads) return
        val isKnown = cellarID == null || cellars.any { it.id == cellarID }
        scope.launch { if (generation == asked) load(withCellars = cellars.isEmpty() || !isKnown) }
    }

    /** Where the strip shows a cellar: all of them first, a cellar just created last. */
    private fun stripIndex(id: String?): Int = if (id == null) -1 else cellars.indexOfFirst { it.id == id }.takeIf { it >= 0 } ?: cellars.size

    fun find(search: CaveSearch) {
        if (search == this.search) return
        this.search = search
        rebuild()
    }

    suspend fun startSearch() {
        hasSearched = true
        if (!isLoading) complete(generation)
    }

    fun showFreeOnly(freeOnly: Boolean) {
        if (freeOnly == this.freeOnly) return
        this.freeOnly = freeOnly
        rebuild()
        if (!freeOnly || isLoading) return
        val asked = generation
        scope.launch { complete(asked) }
    }

    private fun show(page: CuveesPage) {
        val isNew = page.cuvees != cuvees || cards.isEmpty()
        cuvees = page.cuvees
        hasMore = page.hasMore
        knowsFreeSlots = !page.hasMore
        visits[selectedID] = page
        visited = visits.keys.toSet()
        if (isNew) {
            val year = Year.now().value
            cards = page.cuvees.map { CaveCard.of(it, year) }
        }
        rebuild()
    }

    private fun rebuild() {
        rails = CaveRails.of(cards, cellars, selectedID, freeOnly, knowsFreeSlots, search)
    }

    /** The wine a bottle's card stands for, for the page it opens and the sheets that take it out: with that bottle's own slot. */
    fun wine(bottleID: String): Wine? {
        for (cuvee in cuvees) {
            val slot = cuvee.slots.firstOrNull { it.beverageID == bottleID } ?: continue
            return cuvee.wine.copy(
                id = bottleID, purchasePrice = slot.price, cellarId = slot.cellarID, cellarHasSlot = slot.hasSlot,
                cellarRow = slot.row, cellarCol = slot.col, cellarRowLabel = slot.rowLabel, cellarColLabel = slot.colLabel,
            )
        }
        return null
    }

    /** `withCellars` asks the household's cellars again with their first wines. */
    suspend fun load(withCellars: Boolean = true) {
        generation += 1
        val asked = generation
        isLoadingMore = false
        loadMoreFailed = false
        isLoading = true
        loadFailed = false
        // The depth already on screen is refreshed before any row is replaced; only the first page is kept on disk.
        val depth = visits[selectedID]?.cuvees?.size ?: 0
        try {
            var page: CuveesPage
            var fetched = cellars
            try {
                if (withCellars) client.overview(PAGE_SIZE, selectedID).let { page = it.cuvees; fetched = it.cellars }
                else page = client.cuvees(PAGE_SIZE, null, selectedID)
            } catch (refusal: ApiError.Domain) {
                if (refusal.code != "NOT_FOUND" || selectedID == null) throw refusal
                // The cellar left on was deleted, or left behind with a household: every cellar rather than an error.
                if (asked != generation) return
                search = CaveSearch()
                open(null, reset = true)
                return
            }
            if (asked != generation) return
            while (page.hasMore && page.cuvees.size < depth) {
                val more = client.cuvees(minOf(PAGE_SIZE, depth - page.cuvees.size), page.cuvees.lastOrNull()?.key ?: break, selectedID)
                if (asked != generation) return
                if (!more.follows(page.cuvees)) {
                    loadMoreFailed = true
                    return
                }
                page = CuveesPage(page.cuvees + more.cuvees, more.hasMore)
            }
            if (withCellars) {
                // A household change or a removed cellar voids the combined view.
                if (fetched.ids != cellars.ids) visits.keys.retainAll { it in fetched.ids }
                if (!isPreview) WineDetailCache.updateCellars(fetched)
            }
            cellars = fetched
            show(page)
            if (isPreview) return
            cache.keep(CellarSnapshot(page.cuvees.take(PAGE_SIZE), fetched, selectedID, !page.hasMore && page.cuvees.size <= PAGE_SIZE))
            if (page.hasMore && (isSingleCellar || freeOnly || hasSearched)) scope.launch { complete(asked) }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            if (asked != generation) return
            reportError(failure)
            loadFailed = true
        } finally {
            if (asked == generation) isLoading = false
        }
    }

    /** Loads the next page of wines and appends it to the cave. */
    suspend fun loadMore() {
        val last = cuvees.lastOrNull()
        if (isLoading || !hasMore || isLoadingMore || last == null) return
        val asked = generation
        isLoadingMore = true
        loadMoreFailed = false
        try {
            val page = client.cuvees(PAGE_SIZE, last.key, selectedID)
            // The list was reloaded in the meantime.
            if (asked != generation) return
            if (page.follows(cuvees)) show(CuveesPage(cuvees + page.cuvees, page.hasMore)) else loadMoreFailed = true
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            if (asked != generation) return
            loadMoreFailed = true
            reportError(failure)
        } finally {
            if (asked == generation) isLoadingMore = false
        }
    }

    /** The rest of what one page cannot hold, for its free slots and for a search. */
    private suspend fun complete(asked: Int) {
        while (asked == generation && hasMore && !loadMoreFailed) if (isLoadingMore) delay(200) else loadMore()
    }

    /** Asks for the next page when a card close to the end appears. */
    fun prefetch(key: String) {
        if (!hasMore || isLoadingMore) return
        val index = cuvees.indexOfFirst { it.key == key }
        if (index >= 0 && cuvees.size - index <= PREFETCH_THRESHOLD) scope.launch { loadMore() }
    }

    private companion object {
        /**
         * The cave is read whole, in the server's largest page: the server orders by name and the rails by
         * slot, so a shorter page would reorder every rail as the next ones arrive.
         */
        const val PAGE_SIZE = 200
        const val PREFETCH_THRESHOLD = 6
        val List<CellarSummary>.ids get() = mapTo(HashSet<String?>()) { it.id }

        /** A removed cursor makes the server start again: the rows on screen stay, rather than show twice or load forever. */
        fun CuveesPage.follows(previous: List<CellarCuvee>): Boolean {
            val known = previous.mapTo(HashSet()) { it.key }
            return (!hasMore || cuvees.isNotEmpty()) && cuvees.none { it.key in known }
        }
    }
}
