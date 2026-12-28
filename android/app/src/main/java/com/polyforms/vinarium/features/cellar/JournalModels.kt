package com.polyforms.vinarium.features.cellar

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.vector.group
import com.polyforms.vinarium.features.dashboard.HistoryEvent
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.MovementCellar
import com.polyforms.vinarium.shared.folded
import com.polyforms.vinarium.shared.reportError
import java.time.LocalDate
import java.time.ZoneId
import kotlinx.coroutines.CancellationException

/** One movement of the journal, with who made it and the cellar it was made in. */
data class JournalMovement(val wine: HistoryEvent, val actorID: String, val cellarID: String?, val cellarName: String?) {
    val label: String? get() = (wine.place as? BottlePlace.Cellar)?.text ?: MovementCellar.of(cellarID, cellarName)?.name
}

data class HistoryPage(val events: List<JournalMovement>, val hasMore: Boolean, val endCursor: String?)

enum class JournalFilter {
    ALL, ENTRIES, EXITS;

    val label: String get() = when (this) { ALL -> L("Tous"); ENTRIES -> L("Entrées"); EXITS -> L("Sorties") }

    fun accepts(event: HistoryEvent) = this == ALL || event.isEntry == (this == ENTRIES)
}

/** One line of the journal: a movement, or the bottles of one wine taken out the same day by the same person. */
data class JournalRow(val id: Int, val cellar: String?, val cellarID: String?, val bottles: List<HistoryEvent>) {
    val wine: HistoryEvent get() = bottles[0]
    val slots: List<BottlePlace.Slot> get() = bottles.mapNotNull { it.place as? BottlePlace.Slot }
}

data class JournalDay(val date: LocalDate, val rows: List<JournalRow>) {
    /** What two exits must share to be read as one line. */
    private data class Exit(val type: BeverageType, val producer: String, val name: String, val vintage: Int?, val actor: String, val cellar: String)

    companion object {
        private fun normalized(value: String?) = CaveSearch.folded(value.orEmpty()).trim().replace(Regex("\\s+"), " ")

        /** A legacy position does not identify a grid, even if only one is left today. */
        fun group(events: List<JournalMovement>, zone: ZoneId = ZoneId.systemDefault()): List<JournalDay> {
            val days = mutableListOf<Pair<LocalDate, MutableList<JournalRow>>>()
            val exits = mutableMapOf<Exit, Int>()
            events.forEachIndexed { index, movement ->
                val wine = movement.wine
                val day = wine.date.atZone(zone).toLocalDate()
                if (day != days.lastOrNull()?.first) {
                    days += day to mutableListOf()
                    exits.clear()
                }
                val rows = days.last().second
                if (!wine.isEntry && movement.cellarID != null) {
                    val exit = Exit(wine.beverageType, normalized(wine.producer), normalized(wine.name), wine.vintage, movement.actorID, movement.cellarID)
                    val row = exits[exit]
                    if (row != null) {
                        rows[row] = rows[row].copy(bottles = rows[row].bottles + wine)
                        return@forEachIndexed
                    }
                    exits[exit] = rows.size
                }
                rows += JournalRow(index, movement.label, movement.cellarID, listOf(wine))
            }
            return days.map { JournalDay(it.first, it.second) }
        }
    }
}

/** The journal's pages, read a day at a time: a day is only shown once whole. */
class JournalViewModel(private val fetch: suspend (limit: Int, after: String?) -> HistoryPage) {
    /** `cellarID` keeps one cellar's movements; null reads every cellar's. */
    constructor(cellarID: String?) : this({ limit, after -> CellarClient.live.history(limit, after, cellarID) })

    private var events = emptyList<JournalMovement>()
    private var generation = 0
    private var retriesReload = false
    var days by mutableStateOf(emptyList<JournalDay>())
        private set
    var cursor by mutableStateOf<String?>(null)
        private set
    var isLoading by mutableStateOf(false)
        private set
    var hasFailed by mutableStateOf(false)
        private set
    var isLoaded by mutableStateOf(false)
        private set

    fun visibleDays(filter: JournalFilter): List<JournalDay> =
        if (filter == JournalFilter.ALL) days
        else days.mapNotNull { day -> day.rows.filter { filter.accepts(it.wine) }.ifEmpty { null }?.let { JournalDay(day.date, it) } }

    suspend fun reload() = load(isReplacing = true)
    suspend fun retry() = load(isReplacing = retriesReload)
    suspend fun more() {
        if (!isLoading && cursor != null) load(isReplacing = false)
    }

    private suspend fun load(isReplacing: Boolean) {
        generation += 1
        val request = generation
        isLoading = true
        hasFailed = false
        val buffer = (if (isReplacing) emptyList() else events).toMutableList()
        var next = if (isReplacing) null else cursor
        val depth = if (isReplacing) events.size else 0
        try {
            do {
                val page = fetch((depth - buffer.size).coerceIn(40, 100), next)
                if (generation != request) return
                if (page.hasMore && (page.endCursor == null || page.endCursor == next)) throw ApiError.InvalidResponse()
                // A deleted cursor can make the server restart at the newest event: refresh rather than show the same bottles twice.
                val latest = page.events.firstOrNull()?.wine
                val tail = buffer.lastOrNull()?.wine
                if (latest != null && tail != null &&
                    (latest.date > tail.date || latest.date == tail.date && buffer.any { it.wine.date == latest.date && it.wine.wineID == latest.wineID && it.wine.isEntry == latest.isEntry })
                ) {
                    retriesReload = true
                    hasFailed = true
                    return
                }
                next = page.endCursor.takeIf { page.hasMore }
                buffer += page.events
            } while (next != null && buffer.size < depth)
            // A partial day's counts are never shown: the next page is asked once the tail is on screen, even if the filter has no rows.
            val whole = JournalDay.group(buffer)
            days = if (next != null) whole.dropLast(1) else whole
            events = buffer
            cursor = next
            isLoaded = true
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            if (generation != request) return
            retriesReload = isReplacing
            hasFailed = true
            reportError(failure)
        } finally {
            if (generation == request) isLoading = false
        }
    }
}
