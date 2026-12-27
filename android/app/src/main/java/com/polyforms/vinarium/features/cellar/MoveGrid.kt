package com.polyforms.vinarium.features.cellar

import androidx.compose.foundation.layout.offset
import com.polyforms.vinarium.features.wines.WineDetail
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.folded
import kotlin.math.floor
import kotlin.math.roundToInt

/** A slot of a cellar's grid, counted from zero as the server does. */
data class GridSlot(val row: Int, val col: Int) : Comparable<GridSlot> {
    val rowLabel: String get() = rowLetter(row.coerceIn(0, LETTERED_ROWS - 1))
    val colLabel: Int get() = col + 1

    /** "A02", as the tags read it. */
    val label: String get() = SlotTarget.label(rowLabel, colLabel)

    /** "02", under the row's own tab. */
    val column: String get() = "$colLabel".padStart(2, '0')

    override fun compareTo(other: GridSlot) = compareValuesBy(this, other, { it.row }, { it.col })

    companion object {
        /** The slot behind the labels read on the cellar: "A", 1. */
        fun of(rowLabel: String, colLabel: Int) = GridSlot((rowLabel.firstOrNull() ?: 'A') - 'A', colLabel - 1)
    }
}

/** Where a bottle stands or goes: a slot of a cellar, or the cellar alone when it keeps no slots, or beside them, in a case. */
data class MovePlace(val cellarID: String, val slot: GridSlot? = null)

/** A bottle as the move draws it. `look` is its wine's: every bottle of a wine shares one, so a cellar full of the same wine draws it once. */
data class MoveBottle(val id: String, val look: CaveCard) {
    fun isSameWine(other: MoveBottle) = look.id == other.look.id

    companion object {
        fun of(wine: Wine) = MoveBottle(wine.id, look(wine))

        fun of(wine: WineDetail) = of(
            Wine(
                wine.id, wine.name, wine.beverageType, wine.color, wine.subtype, wine.domain, wine.vintage, wine.appellation, wine.region, wine.country, isInCellar = true,
                labelFamily = wine.labelFamily, labelTraits = wine.labelTraits,
            ),
        )

        /** What tells a wine from another: two bottles alike on all of it are the same to move. */
        fun wineKey(wine: Wine): String =
            listOf(CaveSearch.folded(wine.name), wine.domain?.let(CaveSearch::folded), wine.vintage, wine.beverageType, wine.color, wine.subtype).joinToString("|") { it?.toString().orEmpty() }

        fun look(wine: Wine) = CaveCard.of(CellarCuvee(wineKey(wine), wine, emptyList()))
    }
}

/** A bottle going from one place to another, and the one standing there, sent back to `from`. */
data class BottleMove(val bottle: MoveBottle, val from: MovePlace, val to: MovePlace, val traded: MoveBottle? = null)

/** One cellar as a move draws it: the bottle in each slot, and those standing without one (`MoveGrid.swift`). */
data class MoveGrid(
    val cellars: List<CellarSummary>, val cellar: CellarSummary, val rows: Int, val cols: Int,
    val slots: Map<GridSlot, MoveBottle>, val loose: List<MoveBottle>,
) {
    val freeCount: Int get() = maxOf(0, rows * cols - slots.size)

    /** Where a bottle stands in this cellar. */
    fun place(id: String): MovePlace? {
        slots.entries.firstOrNull { it.value.id == id }?.let { return MovePlace(cellar.id, it.key) }
        return if (loose.any { it.id == id }) MovePlace(cellar.id) else null
    }

    fun bottle(at: MovePlace): MoveBottle? = if (at.cellarID == cellar.id) at.slot?.let(slots::get) else null

    /** The cellar once the move is done, whichever end of it stands here. */
    fun applying(move: BottleMove): MoveGrid {
        var grid = this
        if (move.from.cellarID == cellar.id) grid = grid.putting(move.traded, move.bottle, move.from.slot)
        if (move.to.cellarID == cellar.id) grid = grid.putting(move.bottle, move.traded, move.to.slot)
        return grid
    }

    private fun putting(bottle: MoveBottle?, gone: MoveBottle?, slot: GridSlot?): MoveGrid =
        if (slot != null) copy(slots = if (bottle == null) slots - slot else slots + (slot to bottle))
        else copy(loose = listOfNotNull(bottle) + loose.filter { it.id != gone?.id })

    data class Row(val row: Int, val slots: List<GridSlot>) {
        val label: String get() = rowLetter(row)
    }

    /** Bottles standing without a slot, gathered by wine: nothing tells two of one wine apart. */
    data class LooseWine(val bottle: MoveBottle, val count: Int)

    data class LooseKind(val title: String, val wines: List<LooseWine>)

    /**
     * The rows with something to show: every slot, the free ones alone, or what a search finds. `kept`
     * stays whatever the filter: a bottle just put down is never taken away.
     */
    fun shownRows(freeOnly: Boolean = false, search: String = "", kept: GridSlot? = null): List<Row> {
        val filter = SlotSearch.of(search, rows, cols)
        return (0 until rows).mapNotNull { row ->
            val shown = (0 until cols).map { GridSlot(row, it) }.filter { slot ->
                slot == kept || if (filter != null) filter.finds(slot, slots[slot]) else !freeOnly || slot !in slots
            }
            if (shown.isEmpty()) null else Row(row, shown)
        }
    }

    /** The bottles without a slot, the wines by colour first, then the other drinks in the order they came in, as the cave lines them up. */
    fun looseKinds(search: String = ""): List<LooseKind> = looseWines(search).groupBy { it.bottle.look.kind }.entries
        .sortedBy { it.value[0].bottle.look.kindRank }.map { LooseKind(it.key, it.value) }

    fun looseWines(search: String = ""): List<LooseWine> {
        val words = SlotSearch.words(search)
        return loose.filter { bottle -> words.all { it in bottle.look.facts.text } }.groupBy { it.look.id }.values.map { LooseWine(it[0], it.size) }
    }

    companion object {
        /** Null when the household has no such cellar. */
        fun of(grid: CellarGrid, cellarID: String?): MoveGrid? {
            val cellar = grid.cellars.firstOrNull { it.id == cellarID } ?: grid.cellars.firstOrNull { it.isPrimary } ?: return null
            val looks = mutableMapOf<String, CaveCard>()
            val (slotted, loose) = grid.bottles.map { GridSlot.of(it.rowLabel, it.colLabel) to it }.sortedBy { it.first }.map { (slot, held) ->
                val look = looks.getOrPut(MoveBottle.wineKey(held.wine)) { MoveBottle.look(held.wine) }
                (if (held.hasSlot && !cellar.isOpen) slot else null) to MoveBottle(held.wine.id, look)
            }.partition { it.first != null }
            return MoveGrid(
                grid.cellars, cellar, if (cellar.isOpen) 0 else minOf(grid.rows, LETTERED_ROWS), if (cellar.isOpen) 0 else grid.cols,
                slotted.associate { it.first!! to it.second }, loose.map { it.second },
            )
        }
    }
}

/** What is typed to find a slot: "M47", "m 47" and "m" name slots of the cellar, anything else is looked for in its wines. */
private class SlotSearch(private val row: Int?, private val digits: String, private val words: List<String>) {
    fun finds(slot: GridSlot, bottle: MoveBottle?): Boolean {
        if (row == null) return bottle != null && words.all { it in bottle.look.facts.text }
        if (slot.row != row) return false
        val col = digits.toIntOrNull() ?: 0
        // "A0" still being typed: the columns written with a leading zero.
        return if (col > 0) slot.colLabel == col else digits.isEmpty() || slot.colLabel < 10
    }

    companion object {
        fun words(text: String) = CaveSearch.folded(text).split(Regex("\\s+")).filter(String::isNotEmpty)

        fun of(text: String, rows: Int, cols: Int): SlotSearch? {
            val words = words(text).ifEmpty { return null }
            val compact = words.joinToString("").replace("-", "")
            val digits = compact.drop(1)
            val row = compact.firstOrNull()?.let { it - 'a' }
            val namesSlot = row in 0 until rows && digits.length <= 3 && digits.all { it in '0'..'9' } && (digits.toIntOrNull() ?: 0) <= cols
            return SlotSearch(if (namesSlot) row else null, digits, words)
        }
    }
}

/** The line under the move's title: where the bottle leaves from and where it goes. A cellar is named once, and never while the household has only one (`MoveRoute.swift`). */
data class MoveRoute(val from: Side, val to: Side, /** Another bottle comes back the other way. */ val isExchange: Boolean = false) {
    /** `slot` is "A02", or empty while it is not chosen; null without slots. */
    data class Side(/** Null when its name says nothing new. */ val cellar: Cellar? = null, val slot: String? = null) {
        val spoken: String? get() = if (slot == "") null else listOfNotNull(cellar?.name, slot).joinToString(" ").ifEmpty { null }
    }

    data class Cellar(val id: String, val name: String)

    /** One end of the move; without a place, only the cellar looked into is known. */
    data class End(val cellarID: String?, val place: MovePlace? = null) {
        constructor(place: MovePlace) : this(place.cellarID, place)
    }

    /** "De Cave du bas A01 vers Garage B04", without the end still to choose. */
    val spoken: String
        get() {
            val (start, end) = from.spoken to to.spoken
            return if (start != null && end != null) L("De %@ vers %@", start, end) else if (start != null) L("De %@", start) else if (end != null) L("Vers %@", end) else ""
        }

    companion object {
        fun of(from: End, to: End, cellars: List<CellarSummary>, isExchange: Boolean = false) = MoveRoute(
            side(from, cellars.size > 1, cellars), side(to, cellars.size > 1 && from.cellarID != to.cellarID, cellars), isExchange,
        )

        private fun side(end: End, isNamed: Boolean, cellars: List<CellarSummary>): Side {
            val summary = cellars.firstOrNull { it.id == end.cellarID }
            val cellar = summary?.let { Cellar(it.id, it.displayName) }
            // Without a slot, the name is all there is to read.
            if (end.place != null) return if (end.place.slot == null) Side(cellar) else Side(cellar.takeIf { isNamed }, end.place.slot.label)
            return if (isNamed && summary?.isOpen == true) Side(cellar) else Side(cellar.takeIf { isNamed }, "")
        }
    }
}

/** The sizes of a move's rows, worked out from the width and the cellar's columns: every slot of a small cellar fits, a reserve scrolls sideways. In dp. */
class MoveLayout private constructor(val width: Float, val height: Float, /** The slots of a row do not all fit. */ val isWide: Boolean) {
    /** From one row to the next. */
    val pitch: Float get() = height + 19

    /** A title and the bottles under it. */
    val shelfHeight: Float get() = TITLE + pitch

    fun x(index: Int): Float = MARGIN + index * (width + GAP)

    /** How far a row scrolls to show a slot in its middle. */
    fun offset(centering: Int, count: Int, room: Float): Float = (x(centering) + width / 2 - room / 2).coerceIn(0f, maxOf(0f, x(count) - GAP + MARGIN - room))

    companion object {
        const val GAP = 5f
        const val MARGIN = 14f

        /** Above the first row, for its tab. */
        const val TOP = 13f

        /** Around the slots, for the ring of the bottle being moved. */
        const val RING = 4f

        /** The title over the bottles standing without a slot. */
        const val TITLE = 26f

        /** Narrower than this, a slot shows too little of its label: the row scrolls instead. */
        private const val NARROWEST = 41f

        /** Bottles without a slot are drawn at one size, whatever the cellar. */
        val shelf = MoveLayout(56f, 72f, true)

        fun of(room: Float, cols: Int): MoveLayout {
            val columns = maxOf(cols, 1)
            val fitting = floor((room - 2 * MARGIN - (columns - 1) * GAP) / columns)
            val isWide = fitting < NARROWEST
            val side = if (isWide) 50f else minOf(66f, fitting)
            return MoveLayout(side, (side * 1.28f).roundToInt().toFloat().coerceIn(60f, 84f), isWide)
        }
    }
}
