package com.polyforms.vinarium.features.scan.bottles

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.Destination
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException

/**
 * The bottles just written, placed one after another: each gets a slot, a cellar without slots, or
 * stays out for later. The bottles of a wine case go together, set down whole, unless the reader gives
 * them slots. Going back shows where a bottle went and moves it (`BottlePlacementViewModel.swift`).
 */
class BottlePlacementViewModel(
    val bottles: List<BottleToPlace>,
    cellarID: String?,
    private val client: BottleScanClient = BottleScanClient.live,
    private val onFinished: () -> Unit = {},
) {
    var index by mutableIntStateOf(0)
        private set
    var placements by mutableStateOf(emptyMap<String, BottlePlacement>())
        private set

    /** The cellar shown; null until its slots are read. */
    var plan by mutableStateOf<CellarSlots?>(null)
        private set

    /** The cellar shown could not be read, and nothing stands in its place. */
    var loadFailed by mutableStateOf(false)
        private set

    /** The cellar shown, null for the primary one. */
    var cellarID by mutableStateOf(cellarID)
        private set
    var selected by mutableStateOf<String?>(null)
        private set
    var isPlacing by mutableStateOf(false)
        private set

    /** Every bottle went somewhere, or waits outside. */
    var isFinished by mutableStateOf(false)
        private set

    /** The bottle did not go where it was asked to. */
    var placeFailed by mutableStateOf(false)

    /** The lines whose case is emptied: its bottles take slots one by one. */
    private var unpacked by mutableStateOf(emptySet<Int>())

    /** Where a case left whole starts, once bottles before it took slots of their own. */
    private val caseStarts = mutableMapOf<Int, Int>()

    val current: BottleToPlace? get() = bottles.getOrNull(index)

    /** Where the bottle shown already stands, once the reader came back to it. */
    val currentPlacement: BottlePlacement? get() = current?.let { placements[it.id] }
    val canGoBack: Boolean get() = index > 0

    /** The bottles the next tap places: the one shown, or every one left in its case. */
    val group: IntRange
        get() {
            val bottle = current ?: return IntRange.EMPTY
            if (!isWhole) return index..index
            return index until ((index until bottles.size).firstOrNull { bottles[it].line != bottle.line } ?: bottles.size)
        }

    /** The bottle shown stands for its whole case. */
    val isWhole: Boolean get() = current?.let { it.cases > 0 && it.line !in unpacked } == true

    /** Slots can still be given to the bottles of the case, or the case be left whole. */
    val canUnpack: Boolean get() = isWhole && free.isNotEmpty()
    val canRepack: Boolean get() = current?.let { it.cases > 0 && it.line in unpacked } == true

    /** The cellar on screen, for its name and its kind. */
    val shownCellar: CellarSummary? get() = plan?.cellars?.let { cellars -> cellars.firstOrNull { it.id == cellarID } ?: cellars.firstOrNull { it.isPrimary } }

    /** The slots the bottle can take: its own one counts, when it already has one. */
    val free: Set<String>
        get() {
            val plan = plan?.takeIf { !it.isOpen } ?: return emptySet()
            return plan.slots.flatten().toSet() - plan.occupied + setOfNotNull(ownSlot)
        }

    /** The slot the bottle holds in the cellar shown. */
    private val ownSlot: String? get() = slot(currentPlacement)

    private fun slot(placement: BottlePlacement?): String? =
        (placement?.spot as? Destination.Slot)?.takeIf { it.cellarID == shownCellar?.id }?.let { "${it.rowLabel}${it.colLabel}" }

    // The cellar

    /** Reads the cellar shown. What is on screen stays while it is read again. */
    suspend fun load() {
        val asked = cellarID
        loadFailed = false
        val read = try {
            client.plan(asked)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            if (asked != cellarID) return
            reportError(failure)
            loadFailed = plan == null
            return
        }
        if (asked != cellarID) return
        if (read == null) {
            // The remembered cellar is gone: the primary one takes over.
            if (asked == null) {
                loadFailed = plan == null
                return
            }
            cellarID = null
            return load()
        }
        plan = read
        suggest()
    }

    suspend fun show(id: String?) {
        if (id == cellarID || isPlacing) return
        cellarID = id
        plan = null
        selected = null
        load()
    }

    fun select(slot: String) {
        if (slot in free && !isPlacing) selected = slot
    }

    /** The bottle's own slot, else the one chosen while it is still free, else the first free one. */
    private fun suggest() {
        if (selected in free) return
        selected = ownSlot ?: plan?.firstFree
    }

    /** Gives the bottles of the case slots of their own. */
    fun unpack() {
        val bottle = current ?: return
        if (!canUnpack || isPlacing) return
        unpacked += bottle.line
        suggest()
    }

    /** Leaves in the case the bottles from the one shown on. */
    fun repack() {
        val bottle = current ?: return
        if (!canRepack || isPlacing) return
        unpacked -= bottle.line
        caseStarts[bottle.line] = index
    }

    // Placing

    /** Puts the bottle, or its whole case, where the screen shows, then goes on to the next one. */
    suspend fun place() {
        val cellar = shownCellar ?: return
        val plan = plan ?: return
        if (isPlacing || group.isEmpty()) return
        val whole = isWhole
        val slot = if (plan.isOpen || whole) null else selected ?: return
        val spot = when {
            plan.isOpen -> Destination.Open(cellar.id)
            slot == null -> Destination.BesideSlots(cellar.id)
            else -> Destination.Slot(slot.take(1), slot.drop(1).toIntOrNull() ?: return, cellar.id)
        }
        val place = slot?.let(BottlePlace::Slot) ?: BottlePlace.Cellar(cellar.displayName)
        isPlacing = true
        try {
            for (bottle in bottles.slice(group)) {
                val before = placements[bottle.id]
                // Already there: the reader came back to it, or a retry finishes a case.
                if (before?.spot != spot) {
                    client.place(bottle.id, spot, before != null)
                    this.plan = this.plan?.let { it.copy(occupied = it.occupied - setOfNotNull(slot(before)) + setOfNotNull(slot)) }
                }
                placements = placements + (bottle.id to BottlePlacement(spot, place, cellar.displayName, inCase = whole))
            }
            next()
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            reportError(failure)
            placeFailed = true
            // The slot may have been taken meanwhile: show what is really free.
            load()
        } finally {
            isPlacing = false
        }
    }

    /** Puts every bottle in a cellar without slots, where there is nothing to ask. Stops at the first one refused, left on screen to place by hand. */
    suspend fun placeAll(cellar: CellarSummary) {
        while (true) {
            val bottle = current ?: break
            try {
                client.place(bottle.id, Destination.Open(cellar.id), false)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (failure: Exception) {
                reportError(failure)
                return
            }
            placements = placements + (bottle.id to BottlePlacement(Destination.Open(cellar.id), BottlePlace.Cellar(cellar.displayName), cellar.displayName, inCase = bottle.cases > 0))
            index += 1
        }
        finish()
    }

    /** The bottle stays as it is, out of the cellar or where it was put; the next one comes. */
    fun skip() {
        if (!isPlacing) next()
    }

    suspend fun back() {
        if (!canGoBack || isPlacing) return
        index -= 1
        val line = current?.line
        if (isWhole && line != null) {
            // A case left whole is one step; the bottles that left it before are one each.
            val start = caseStarts[line] ?: bottles.indexOfFirst { it.line == line }
            if (start <= index) index = start else unpacked += line
        }
        selected = null
        currentPlacement?.let { placement ->
            val isShown = shownCellar?.id == placement.spot.cellarID
            cellarID = placement.spot.cellarID
            if (!isShown) plan = null
        }
        suggest()
        // Read again: moving onto a slot taken meanwhile would swap the two bottles.
        load()
    }

    /** Every bottle left waits out of the cellar. */
    fun finish() {
        isFinished = true
        onFinished()
    }

    private fun next() {
        val following = group.last + 1
        if (following >= bottles.size) return finish()
        index = following
        selected = null
        suggest()
    }

    /** One line per wine, its bottles' places in the order they were given. */
    val placed: List<PlacedBatch>
        get() = bottles.groupBy { it.line }.values.map { group ->
            val first = group.first()
            PlacedBatch(first.id, first.producer, first.look, group.size, first.cases, group.mapNotNull { placements[it.id] })
        }
}
