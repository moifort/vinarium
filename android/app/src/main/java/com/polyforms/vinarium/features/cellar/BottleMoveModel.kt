package com.polyforms.vinarium.features.cellar

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await

/** A bottle flying from one slot to another, and the one it trades with coming back. Told apart by identity. */
class MoveFlight(val legs: List<Leg>) {
    data class Leg(val bottle: MoveBottle, val from: GridSlot, val to: GridSlot, /** The bottle being moved, above the one it trades with. */ val isLeading: Boolean)

    companion object {
        const val DURATION = 460
    }
}

/** What moving a bottle asks of the server. */
interface BottleMoveClient {
    /** One cellar as it stands now, the primary when null. Null once the cellar is gone. */
    suspend fun grid(cellarID: String?): MoveGrid?

    /** Puts a bottle at a place; the bottle standing there takes the one left. */
    suspend fun move(bottleID: String, to: MovePlace)

    companion object {
        val live = object : BottleMoveClient {
            override suspend fun grid(cellarID: String?) = try {
                MoveGrid.of(CellarClient.live.grid(withSuggestion = false, cellarID), cellarID)
            } catch (refusal: ApiError.Domain) {
                if (refusal.code == "NOT_FOUND" && cellarID != null) null else throw refusal
            }

            override suspend fun move(bottleID: String, to: MovePlace) =
                CellarClient.live.move(bottleID, to.slot?.let { Destination.Slot(it.rowLabel, it.colLabel, to.cellarID) } ?: Destination.Open(to.cellarID))
        }
    }
}

/**
 * Moves a bottle, or fills a free slot. A tap moves it at once on screen; the server is told once the
 * time to undo is over, so undoing writes nothing (`BottleMoveViewModel.swift`).
 */
class BottleMoveModel(
    private val purpose: Purpose,
    cellars: List<CellarSummary> = emptyList(),
    initialCellarID: String? = null,
    private val client: BottleMoveClient = BottleMoveClient.live,
    /** Outlives the sheet: a move shown as done is written even once it is closed. */
    private val scope: CoroutineScope = accountScope,
    /** How long a move can be undone, in milliseconds. */
    val undoDelay: Long = 1800,
    private val sleep: suspend (Long) -> Unit = { delay(it) },
    /** Told of a move once written, even after the sheet is closed. */
    private val onWritten: (BottleMove) -> Unit = {},
) {
    sealed interface Purpose {
        /** A bottle looks for its place. */
        data class Place(val bottle: MoveBottle, val from: MovePlace) : Purpose

        /** A free slot looks for its bottle. */
        data class Fill(val target: SlotTarget) : Purpose
    }

    sealed interface Phase {
        data object Choosing : Phase

        /** Done on screen, and still only there. */
        data class Moved(val move: BottleMove) : Phase
        data class Writing(val move: BottleMove) : Phase

        /** On its way back: the move was refused. */
        data object Returning : Phase
        data class Finished(val move: BottleMove) : Phase
    }

    var phase by mutableStateOf<Phase>(Phase.Choosing)
        private set
    var cellars by mutableStateOf(cellars)
        private set

    /** The cellar asked for, null for the primary. */
    var cellarID by mutableStateOf<String?>(null)
        private set
    var loadFailed by mutableStateOf(false)
        private set
    var flight by mutableStateOf<MoveFlight?>(null)
        private set

    /** The slot chosen was taken meanwhile: the exchange to offer instead. */
    var taken by mutableStateOf<BottleMove?>(null)
        private set
    var error by mutableStateOf<String?>(null)
    var freeOnly by mutableStateOf(false)
    var search by mutableStateOf("")
    var isSearching by mutableStateOf(false)
        private set

    /** The bottle being moved and where it stands. Null when a slot looks for its bottle. */
    private var moving by mutableStateOf((purpose as? Purpose.Place)?.bottle)
    private var source by mutableStateOf((purpose as? Purpose.Place)?.from)
    private var grids by mutableStateOf(emptyMap<String, MoveGrid>())
    private var gridsBefore = emptyMap<String, MoveGrid>()
    private var countdown: Job? = null

    init {
        cellarID = initialCellarID ?: when (purpose) {
            is Purpose.Place -> {
                // A cellar without slots has none to offer its own bottle: another one opens.
                val isOpen = cellars.firstOrNull { it.id == purpose.from.cellarID }?.isOpen ?: (purpose.from.slot == null)
                if (isOpen) cellars.firstOrNull { !it.isOpen }?.id else purpose.from.cellarID.ifEmpty { null }
            }
            is Purpose.Fill -> purpose.target.cellarID
        }
    }

    val shownCellar: CellarSummary? get() = cellars.firstOrNull { it.id == cellarID } ?: cellars.firstOrNull { it.isPrimary }
    val grid: MoveGrid? get() = shownCellar?.let { grids[it.id] }

    /** The free slot to fill, when that is what was asked. */
    val target: MovePlace? = (purpose as? Purpose.Fill)?.target?.let { MovePlace(it.cellarID, GridSlot.of(it.rowLabel, it.colLabel)) }

    /** The move shown as done, until it is written or undone. */
    val pending: BottleMove?
        get() = when (val phase = phase) {
            is Phase.Moved -> phase.move
            is Phase.Writing -> phase.move
            is Phase.Finished -> phase.move
            Phase.Choosing, Phase.Returning -> null
        }

    /** The bottle ringed: the one being moved, or put in the free slot. */
    val ringedBottleID: String? get() = pending?.bottle?.id ?: moving?.id

    /** Where the bottle to move stands. */
    val origin: MovePlace? get() = pending?.from ?: source
    val rows: List<MoveGrid.Row>
        get() {
            val grid = grid ?: return emptyList()
            return grid.shownRows(freeOnly, search, listOfNotNull(pending?.to, taken?.to).firstOrNull { it.cellarID == grid.cellar.id }?.slot)
        }
    val route: MoveRoute
        get() {
            pending?.let { return MoveRoute.of(MoveRoute.End(it.from), MoveRoute.End(it.to), cellars, isExchange = it.traded != null) }
            val here = MoveRoute.End(shownCellar?.id)
            return MoveRoute.of(source?.let { MoveRoute.End(it) } ?: here, target?.let { MoveRoute.End(it) } ?: here, cellars)
        }

    /** A place as a sentence reads it: "A01", or the cellar's name when it has no slot. */
    fun text(place: MovePlace): String = place.slot?.label ?: cellars.firstOrNull { it.id == place.cellarID }?.displayName.orEmpty()

    fun search(isSearching: Boolean) {
        this.isSearching = isSearching
        search = ""
        if (isSearching) freeOnly = false
    }

    fun show(id: String?) {
        if (phase != Phase.Choosing || id == shownCellar?.id) return
        cellarID = id
        freeOnly = false
        search(false)
        loadFailed = false
        taken = null
        flight = null
    }

    suspend fun load() {
        if (grid != null) return
        loadFailed = false
        val asked = cellarID
        try {
            val fresh = client.grid(asked)
            if (asked != cellarID) return
            // Deleted since the cellars were read: the primary one shows.
            if (fresh == null) cellarID = null else if (phase == Phase.Choosing) receive(fresh)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            reportError(failure)
            if (asked == cellarID) loadFailed = true
        }
    }

    private fun receive(fresh: MoveGrid) {
        cellars = fresh.cellars
        grids = grids + (fresh.cellar.id to fresh)
        // The cellar is right about where the bottle stands, not the page that opened this one.
        val id = moving?.id ?: return
        val place = fresh.place(id) ?: return
        source = place
        moving = place.slot?.let(fresh.slots::get) ?: fresh.loose.firstOrNull { it.id == id }
    }

    /**
     * A slot tapped: a free one takes the bottle, another bottle trades places with it, and another
     * bottle of the same wine becomes the one to move.
     */
    fun tap(slot: GridSlot) {
        val grid = grid
        if (phase != Phase.Choosing || grid == null) return
        taken = null
        val place = MovePlace(grid.cellar.id, slot)
        val there = grid.slots[slot]
        val (moving, source) = moving to source
        if (target != null) {
            if (there != null && place != target) begin(BottleMove(there, place, target, grids[target.cellarID]?.bottle(target)))
        } else if (moving != null && source != null && there?.id != moving.id) {
            if (there != null && there.isSameWine(moving)) {
                this.moving = there
                this.source = place
            } else begin(BottleMove(moving, source, place, there))
        }
    }

    /** A bottle without a slot goes to the free one. */
    fun take(bottle: MoveBottle) {
        val grid = grid
        if (phase != Phase.Choosing || target == null || grid == null) return
        taken = null
        begin(BottleMove(bottle, MovePlace(grid.cellar.id), target, grids[target.cellarID]?.bottle(target)))
    }

    /** The bottle goes into the cellar shown, which keeps no slots. */
    fun store() {
        val (grid, bottle, from) = Triple(grid, moving, source)
        if (phase != Phase.Choosing || grid?.cellar?.isOpen != true || bottle == null || from == null || from.cellarID == grid.cellar.id) return
        begin(BottleMove(bottle, from, MovePlace(grid.cellar.id)))
    }

    fun undo() {
        val move = (phase as? Phase.Moved)?.move ?: return
        countdown?.cancel()
        giveBack(move)
        phase = Phase.Choosing
    }

    /** Trades with the bottle found in the slot chosen. */
    fun exchange() {
        val move = taken
        if (phase != Phase.Choosing || move == null) return
        taken = null
        begin(move)
    }

    fun dismissTaken() {
        taken = null
    }

    /** Writes the move without waiting: the screen, or the app, is going away. */
    fun writeNow() {
        val move = (phase as? Phase.Moved)?.move ?: return
        countdown?.cancel()
        countdown = scope.launch { write(move) { reread(move) } }
    }

    private fun begin(move: BottleMove) {
        val shown = rows
        gridsBefore = grids
        grids = grids.mapValues { it.value.applying(move) }
        flight = takeOff(move, shown)
        phase = Phase.Moved(move)
        countdown = scope.launch {
            sleep(maxOf(0, undoDelay - CHECK_LEAD))
            val seen = async { reread(move) }
            sleep(minOf(CHECK_LEAD, undoDelay))
            write(move) { seen.await() }
        }
    }

    /** Puts everything back where it stood. */
    private fun giveBack(move: BottleMove) {
        val shown = rows
        grids = gridsBefore
        flight = takeOff(BottleMove(move.bottle, move.to, move.from, move.traded), shown)
    }

    /** The bottles fly when both slots are on screen before they leave. */
    private fun takeOff(move: BottleMove, rows: List<MoveGrid.Row>): MoveFlight? {
        val shown = shownCellar?.id ?: return null
        val (from, to) = (move.from.slot ?: return null) to (move.to.slot ?: return null)
        if (move.from.cellarID != shown || move.to.cellarID != shown || !listOf(from, to).all { slot -> rows.any { slot in it.slots } }) return null
        return MoveFlight(listOfNotNull(MoveFlight.Leg(move.bottle, from, to, true), move.traded?.let { MoveFlight.Leg(it, to, from, false) }))
    }

    /** The cellar the bottle goes to, read again: it may be shared, and a slot filled since would trade its bottle without a word. A read that fails stops nothing. */
    private suspend fun reread(move: BottleMove): MoveGrid? = if (move.to.slot == null) null else quietly { client.grid(move.to.cellarID) }

    private suspend fun quietly(read: suspend () -> MoveGrid?): MoveGrid? = try {
        read()
    } catch (cancelled: CancellationException) {
        throw cancelled
    } catch (failure: Exception) {
        null
    }

    private suspend fun write(move: BottleMove, seen: suspend () -> MoveGrid?) {
        phase = Phase.Writing(move)
        val now = seen()
        val there = now?.bottle(move.to)
        if (now != null && there != null && there.id != move.traded?.id && there.id != move.bottle.id) {
            giveBack(move)
            if (flight != null) {
                phase = Phase.Returning
                sleep(MoveFlight.DURATION.toLong())
                flight = null
            }
            receive(now)
            if (shownCellar?.id != move.to.cellarID) {
                cellarID = move.to.cellarID
                freeOnly = false
                search(false)
            }
            phase = Phase.Choosing
            taken = BottleMove(move.bottle, source ?: move.from, move.to, there)
            return
        }
        try {
            client.move(move.bottle.id, move.to)
            finish(move)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            // The answer may be all that was lost: the cellar tells.
            if (quietly { client.grid(move.to.cellarID) }?.place(move.bottle.id) == move.to) {
                finish(move)
                return
            }
            giveBack(move)
            phase = Phase.Choosing
            error = reportError(failure)
        }
    }

    private fun finish(move: BottleMove) {
        onWritten(move)
        phase = Phase.Finished(move)
    }

    private companion object {
        /** The slot is read again this long before the move is written. */
        const val CHECK_LEAD = 700L
    }
}
