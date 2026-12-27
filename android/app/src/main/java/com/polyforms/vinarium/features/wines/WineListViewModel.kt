package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.outlined.Map
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.SnapshotCache
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.day
import com.polyforms.vinarium.shared.reportError
import java.text.Collator
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withContext
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.serializer

/**
 * The paginated wine list. It opens on the page it closed on, read from disk, and refreshes it
 * silently underneath. Every view, sort and filter keeps its own snapshot, so switching between them
 * never empties the list either (`WineListViewModel.swift`).
 */
class WineListViewModel(opening: WineListOpening, private val scope: CoroutineScope, private val client: WineClient = WineClient.live) {
    var filters by mutableStateOf(WineListFilters.stored().opened(opening))
        private set

    /** Pages accumulated from the server, in the current sort order. */
    var wines by mutableStateOf(cache.read().orEmpty())
        private set
    var groups by mutableStateOf(emptyList<WineGroup>())
        private set

    /** True from the start, or "no wine" would flash before the first load; a cached list has nothing to wait for. */
    var isLoading by mutableStateOf(wines.isEmpty())
        private set
    private var isLoadingMore = false
    var hasMore by mutableStateOf(false)
        private set

    /** The last page asked failed: the sentinel goes rather than spin forever, and a pull reloads the list. */
    var loadMoreFailed by mutableStateOf(false)
        private set
    var loadFailed by mutableStateOf(false)
        private set

    /** The first page of the view on screen, on disk. Bump the version whenever [Wine] changes shape. */
    private val cache get() = SnapshotCache(filters.cacheKey, 1, ListSerializer(Wine.serializer()))
    private var reloading: Job? = null

    /** An answer from a previous view can arrive after the current one's: each reload voids the earlier ones. */
    private var generation = 0
    private var inFlight: Pair<Int, CompletableDeferred<Unit>>? = null

    init {
        regroup()
    }

    fun turn(to: WineListFilters) {
        if (to == filters) return
        filters = to
        to.save()
        reloading?.cancel()
        generation += 1
        cache.read()?.let {
            wines = it
            regroup()
        }
        hasMore = false
        isLoadingMore = false
        loadMoreFailed = false
        loadFailed = false
        isLoading = true
        reloading = scope.launch { load() }
    }

    /** Asks page 0 again after a change without taking the rows away; the pages on their way are void. */
    fun reloadInPlace() {
        reloading?.cancel()
        generation += 1
        isLoadingMore = false
        loadMoreFailed = false
        reloading = scope.launch { load() }
    }

    suspend fun load() = loadFirstPage(showsLoader = true)

    /** Pulled: never raises the loader, the ring of the pull is the only progress shown. */
    suspend fun refresh() = loadFirstPage(showsLoader = false)

    /** One load per view at a time: a call made meanwhile waits for that answer instead of asking again. */
    private suspend fun loadFirstPage(showsLoader: Boolean) {
        inFlight?.let { (asked, answer) -> if (asked == generation) return answer.await() }
        val mine = generation to CompletableDeferred<Unit>()
        inFlight = mine
        try {
            fetchFirstPage(showsLoader)
        } finally {
            if (inFlight === mine) inFlight = null
            mine.second.complete(Unit)
        }
    }

    private suspend fun fetchFirstPage(showsLoader: Boolean) {
        val asked = generation
        if (showsLoader) isLoading = true
        loadFailed = false
        try {
            val page = client.list(filters, PAGE_SIZE, null)
            if (asked != generation) return
            wines = page.items
            hasMore = page.hasMore
            loadMoreFailed = false
            regroup()
            val (cache, first) = cache to wines.take(PAGE_SIZE)
            withContext(Dispatchers.IO) { cache.write(first) }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            if (asked != generation) return
            reportError(failure)
            loadFailed = true
        }
        if (asked == generation) isLoading = false
    }

    suspend fun loadMore() {
        val last = wines.lastOrNull()
        if (!hasMore || isLoadingMore || last == null) return
        val asked = generation
        isLoadingMore = true
        loadMoreFailed = false
        try {
            val page = client.list(filters, PAGE_SIZE, last.id)
            if (asked != generation) return
            // A bottle moved between two pages comes back once.
            wines = (wines + page.items).distinctBy { it.id }
            hasMore = page.hasMore
            regroup()
        } catch (cancelled: CancellationException) {
            if (asked == generation) isLoadingMore = false
            throw cancelled
        } catch (failure: Exception) {
            if (asked != generation) return
            loadMoreFailed = true
            reportError(failure)
        }
        isLoadingMore = false
    }

    /** Asks for the next page when a row close to the end appears. */
    fun prefetch(wineID: String) {
        if (!hasMore || isLoadingMore) return
        val index = wines.indexOfFirst { it.id == wineID }
        if (index >= 0 && wines.size - index <= PREFETCH_THRESHOLD) scope.launch { loadMore() }
    }

    private fun regroup() {
        groups = WineGroup.of(wines, filters)
    }

    private companion object {
        const val PAGE_SIZE = 15

        /** Well below a page, or the next one would load as soon as the first shows. */
        const val PREFETCH_THRESHOLD = 5
    }
}

/** A section of the list. The server filters and paginates; the grouping alone is done here. */
data class WineGroup(val label: String, val wines: List<Wine>) {
    companion object {
        private class Keyed(val key: Double, val label: String, val wine: Wine)

        fun of(wines: List<Wine>, filters: WineListFilters): List<WineGroup> {
            val (sort, descending) = filters.sort to filters.descending
            val order = compareBy<Wine> { value(it, sort) }
            val sorted = wines.sortedWith(if (descending) order.reversed() else order)
            val unnamed = L("Sans nom")
            val groups = sorted.map { keyed(it, sort, filters.mode, unnamed) }.groupBy { it.label }
            val names = Collator.getInstance()
            val ordered = when (sort) {
                // No number orders these: by name, whoever has none last whatever the direction.
                WineSort.REGION, WineSort.PERSON -> {
                    val byName = if (descending) groups.entries.sortedWith(compareBy<Map.Entry<String, List<Keyed>>, String>(names) { it.key }.reversed())
                    else groups.entries.sortedWith(compareBy(names) { it.key })
                    if (sort == WineSort.PERSON) byName.sortedBy { it.key == unnamed } else byName
                }
                else -> if (descending) groups.entries.sortedByDescending { it.value.first().key } else groups.entries.sortedBy { it.value.first().key }
            }
            return ordered.map { entry -> WineGroup(entry.key, entry.value.map { it.wine }) }
        }

        private fun keyed(wine: Wine, sort: WineSort, mode: WineListMode, unnamed: String): Keyed = when (sort) {
            WineSort.UPDATED_AT -> {
                val day = wine.updatedAt.day
                Keyed(day.year * 100.0 + day.monthValue, monthHeading(day), wine)
            }
            WineSort.VINTAGE -> Keyed((wine.vintage ?: 0).toDouble(), wine.vintage?.toString() ?: L("Sans millésime"), wine)
            WineSort.REGION -> Keyed(0.0, wine.region ?: L("Sans région"), wine)
            // Drinks without a colour group by type, after the wines.
            WineSort.COLOR -> Keyed(colorRank(wine), wine.color?.label ?: wine.beverageType.label, wine)
            WineSort.PRICE -> priceRange(wine.purchasePrice).let { (order, label) -> Keyed(order, label, wine) }
            WineSort.PERSON -> Keyed(0.0, (if (mode == WineListMode.GIFTED) wine.giftedBy else wine.recommendedBy) ?: unnamed, wine)
        }

        /** What orders the wines inside a group, in step with the groups. */
        private fun value(wine: Wine, sort: WineSort): Double = when (sort) {
            WineSort.UPDATED_AT, WineSort.PERSON -> wine.updatedAt.toEpochMilli().toDouble()
            WineSort.VINTAGE -> (wine.vintage ?: 0).toDouble()
            WineSort.REGION -> 0.0
            WineSort.COLOR -> colorRank(wine)
            WineSort.PRICE -> wine.purchasePrice ?: 0.0
        }

        private fun colorRank(wine: Wine): Double = (wine.color?.ordinal ?: (WineColor.entries.size + wine.beverageType.ordinal)).toDouble()

        /** The thresholds stay in euros, as the stored price; the labels show them in the person's currency. */
        private fun priceRange(price: Double?): Pair<Double, String> {
            fun bound(eur: Int) = Money.formatted(eur.toDouble(), 0)
            return when {
                price == null -> 999.0 to L("Sans prix")
                price < 10 -> 0.0 to "< ${bound(10)}"
                price < 20 -> 1.0 to "${bound(10)}–${bound(20)}"
                price < 50 -> 2.0 to "${bound(20)}–${bound(50)}"
                price < 100 -> 3.0 to "${bound(50)}–${bound(100)}"
                else -> 4.0 to "${bound(100)}+"
            }
        }
    }
}

/** "Décembre 2025": a heading, so its first letter is a capital in every language. */
fun monthHeading(day: LocalDate): String =
    DateTimeFormatter.ofPattern("LLLL yyyy", Locale.getDefault()).format(day).replaceFirstChar { it.titlecase(Locale.getDefault()) }
