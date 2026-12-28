package com.polyforms.vinarium.features.wines

import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.shared.SnapshotCache
import com.polyforms.vinarium.shared.SnapshotCaches
import com.polyforms.vinarium.shared.accountScope
import java.io.File
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.serializer

/**
 * The wine pages opened lately, in memory and on disk: reopening one, even after a relaunch, draws it
 * whole on its first frame while a silent refresh checks it with the server. One request at a time per
 * wine, so a tap on a row can start it before its page slides in (`WineDetailCache.swift`). Read and
 * written on the main thread, files apart; cleared with the account.
 */
object WineDetailCache {
    data class Entry(val detail: WineDetail, val cellars: List<CellarSummary>)

    private const val VERSION = 2
    private const val MAX_IN_MEMORY = 60
    private const val MAX_ON_DISK = 120
    private const val PREFIX = "wine-sheet-"
    private val entries = object : LinkedHashMap<String, Entry>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: Map.Entry<String, Entry>) = size > MAX_IN_MEMORY
    }
    private val inFlight = mutableMapOf<String, Deferred<Entry>>()
    private val cellarsSnapshot = SnapshotCache("wine-detail-cellars", VERSION, ListSerializer(CellarSummary.serializer()))
    private var known: List<CellarSummary>? = null

    /** A write asked before a sign-out does not come back after it. */
    @Volatile private var generation = 0
    private var writes = 0

    @OptIn(ExperimentalCoroutinesApi::class)
    private val disk = Dispatchers.IO.limitedParallelism(1)

    init {
        SnapshotCaches.alsoClear {
            generation += 1
            entries.clear()
            inFlight.clear()
            known = null
        }
    }

    val latestCellars: List<CellarSummary> get() = known ?: cellarsSnapshot.read().orEmpty().also { known = it }

    /** A miss in memory reads one small file, so the first frame is the whole page. */
    fun entry(id: String): Entry? = entries[id] ?: snapshot(id).read()?.let { Entry(it, latestCellars) }?.also { entries[id] = it }

    /** Starts the request as the row is tapped. */
    fun prefetch(id: String) {
        request(id, isForced = false)
    }

    /** The answer of the request on its way, or of a new one. */
    suspend fun fetch(id: String, isForced: Boolean = false, client: WineClient = WineClient.live): Entry = request(id, isForced, client).await()

    private fun request(id: String, isForced: Boolean, client: WineClient = WineClient.live): Deferred<Entry> {
        if (!isForced) inFlight[id]?.takeIf { it.isActive }?.let { return it }
        val account = generation
        lateinit var mine: Deferred<Entry>
        mine = accountScope.async(start = CoroutineStart.LAZY) {
            val (detail, cellars) = client.detail(id)
            if (account == generation) {
                if (cellars.isNotEmpty()) updateCellars(cellars)
                // Asked again or changed since: this answer is from before.
                if (inFlight[id] === mine) store(detail, cellars)
            }
            Entry(detail, cellars.ifEmpty { latestCellars })
        }
        inFlight[id] = mine
        mine.start()
        return mine
    }

    fun update(detail: WineDetail) {
        inFlight.remove(detail.id)
        store(detail, entries[detail.id]?.cellars.orEmpty())
    }

    private fun store(detail: WineDetail, cellars: List<CellarSummary>) {
        entries[detail.id] = Entry(detail, cellars.ifEmpty { latestCellars })
        writes += 1
        val prunes = writes % 20 == 0
        write {
            snapshot(detail.id).write(detail)
            if (prunes) SnapshotCaches.folder.listFiles { file -> file.name.startsWith(PREFIX) }.orEmpty().sortedByDescending { it.lastModified() }.drop(MAX_ON_DISK).forEach(File::delete)
        }
    }

    fun updateCellars(cellars: List<CellarSummary>) {
        if (cellars.isEmpty() || cellars == known) return
        known = cellars
        write { cellarsSnapshot.write(cellars) }
    }

    fun remove(id: String) {
        entries.remove(id)
        inFlight.remove(id)
        write { snapshot(id).remove() }
    }

    private fun write(work: () -> Unit) {
        val account = generation
        accountScope.launch(disk) { if (account == generation) work() }
    }

    private fun snapshot(id: String) = SnapshotCache(PREFIX + id.map { if (it.isLetterOrDigit() || it == '-') it else '_' }.joinToString(""), VERSION, WineDetail.serializer())
}
