package com.polyforms.vinarium.features.cellar

import androidx.compose.foundation.layout.size
import kotlinx.serialization.Serializable

/** Where one bottle of a wine stands, the bottle itself or another of the same wine. */
@Serializable
data class CuveeSlot(
    val beverageID: String,
    val cellarID: String,
    val row: Int,
    val col: Int,
    val rowLabel: String,
    val colLabel: Int,
    /** False in a cellar without slots: the row and column only order the bottles. */
    val hasSlot: Boolean = true,
    /** What this very bottle cost, in euros. Read by the cave, not by the wine's page. */
    val price: Double? = null,
) {
    val label: String get() = "$rowLabel$colLabel"
}

/**
 * One cellar's share of a wine's bottles, as the wine page's cave tile and the cave screen's cards
 * draw it: a small plan with the bottles lit, and their coordinates to read beside it.
 */
data class CellarStock(
    /** The cellar's id. */
    val id: String,
    val name: String,
    val count: Int,
    val plan: Plan,
    /** What to read beside the plan, in grid order: "A1", or a run of neighbours "C08–10" in a large reserve. */
    val positions: List<String>,
) {
    sealed interface Plan {
        /** The whole cellar as dots, one per slot. `lit` holds the dots with a bottle, numbered row by row. */
        data class Dots(val rows: Int, val cols: Int, val lit: Set<Int>) : Plan

        /** A large reserve as [ZONE_COLS] × [ZONE_ROWS] rectangles; `lit` holds the zones with a bottle, row by row. */
        data class Zones(val lit: Set<Int>) : Plan

        /** The cellar's size is unknown: a pin stands for it. */
        data object Pin : Plan

        /** A cellar without slots: nothing to locate, an icon stands for it. */
        data object Open : Plan
    }

    companion object {
        const val ZONE_COLS = 10
        const val ZONE_ROWS = 5

        /** Past this many rows or columns a cellar is a reserve: drawn in zones, its neighbours read as runs. */
        const val RESERVE_SIDE = 12

        fun isReserve(rows: Int, cols: Int) = rows > RESERVE_SIDE || cols > RESERVE_SIDE

        /** The share of a cellar as the server lists the wine's bottles in it; a size of zero means it is unknown. */
        fun of(id: String, name: String, rows: Int, cols: Int, bottles: List<CuveeSlot>): CellarStock {
            val placed = ordered(bottles.filter { it.hasSlot })
            val inside = placed.filter { it.row < rows && it.col < cols }
            val reserve = isReserve(rows, cols)
            return CellarStock(
                id, name, bottles.size,
                plan = when {
                    placed.isEmpty() && bottles.isNotEmpty() -> Plan.Open
                    rows <= 0 || cols <= 0 || inside.isEmpty() -> Plan.Pin
                    reserve -> Plan.Zones(inside.map { minOf(ZONE_ROWS - 1, it.row * ZONE_ROWS / rows) * ZONE_COLS + minOf(ZONE_COLS - 1, it.col * ZONE_COLS / cols) }.toSet())
                    else -> Plan.Dots(rows, cols, inside.map { it.row * cols + it.col }.toSet())
                },
                positions = if (reserve) runs(placed).map(::runLabel) else placed.map { it.label },
            )
        }

        private fun ordered(slots: List<CuveeSlot>) = slots.sortedWith(compareBy({ it.row }, { it.col }))

        /** The slots in grid order, neighbours on a row gathered into one run. */
        fun runs(slots: List<CuveeSlot>): List<List<CuveeSlot>> = ordered(slots).fold(mutableListOf<MutableList<CuveeSlot>>()) { runs, slot ->
            val last = runs.lastOrNull()?.last()
            if (last != null && last.row == slot.row && slot.colLabel == last.colLabel + 1) runs.last() += slot else runs += mutableListOf(slot)
            runs
        }

        private fun padded(number: Int) = if (number < 10) "0$number" else "$number"

        /** A run as the reserve reads it: "C08–10", or "X92" alone. */
        fun runLabel(run: List<CuveeSlot>): String = run.first().rowLabel + columnLabel(run)

        /** A run by its columns alone, under its row's tab: "08–10", or "01" alone. */
        fun columnLabel(run: List<CuveeSlot>): String =
            if (run.size == 1) padded(run[0].colLabel) else "${padded(run.first().colLabel)}–${padded(run.last().colLabel)}"
    }
}
