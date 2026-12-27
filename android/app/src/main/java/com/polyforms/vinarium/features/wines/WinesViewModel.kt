package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.outlined.Map
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.shared.SnapshotCache
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withContext
import kotlinx.serialization.serializer

/**
 * The last tab's first page. It opens on what it showed last time, from disk, and the server's answer
 * replaces it in place.
 */
class WinesViewModel(private val client: WineClient = WineClient.live, private val photos: CompanionPhotoCache = CompanionPhotoCache()) {
    /** Bump the version whenever [WinesShowcase] changes shape. */
    private val cache = SnapshotCache("wines-showcase", 1, WinesShowcase.serializer())
    var showcase by mutableStateOf(cache.read())
        private set

    /** The recommenders' portraits kept on this phone, by wine. */
    var portraits by mutableStateOf<Map<String, Thumbnail>>(emptyMap())
        private set
    var loadFailed by mutableStateOf(false)
        private set
    private var inFlight: CompletableDeferred<Unit>? = null

    /** One load at a time: a call made meanwhile waits for the same answer. */
    suspend fun load() {
        inFlight?.let { return it.await() }
        val mine = CompletableDeferred<Unit>()
        inFlight = mine
        try {
            fetch()
        } finally {
            inFlight = null
            mine.complete(Unit)
        }
    }

    /** After a change: an answer already on its way may have been read before it, so the lists are asked again. */
    suspend fun reload() {
        inFlight?.await()
        load()
    }

    private suspend fun fetch() {
        loadFailed = false
        try {
            val fetched = coroutineScope {
                val inCellar = async { wines(WineListFilters(status = WineStatusFilter.IN_CELLAR)) }
                val tasted = async { wines(WineListFilters(status = WineStatusFilter.CONSUMED)) }
                val favorites = async { wines(WineListFilters(WineListMode.FAVORITES)) }
                val gifted = async { wines(WineListFilters(WineListMode.GIFTED)) }
                val recommended = async { wines(WineListFilters(WineListMode.RECOMMENDED)) }
                val lists = listOf(inCellar, tasted, favorites, gifted, recommended).awaitAll()
                withContext(Dispatchers.Default) { WinesShowcase.of(lists[0], lists[1], lists[2], lists[3], lists[4]) }
            }
            showcase = fetched
            withContext(Dispatchers.IO) { cache.write(fetched) }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            reportError(failure)
            loadFailed = true
        }
        portraits = withContext(Dispatchers.IO) {
            showcase?.recommended.orEmpty().mapNotNull { advice ->
                val recommender = photos.readPeople(advice.bottle.id).recommender
                recommender?.takeIf { it.name == advice.person }?.thumbnail?.let { advice.bottle.id to it }
            }.toMap()
        }
    }

    /** Each of these views comes back whole, whatever the page size asked. */
    private suspend fun wines(filters: WineListFilters) = client.list(filters, 15, null).items
}
