package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.graphql.fragment.CellarFields
import com.polyforms.vinarium.graphql.type.CellarLayout
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.SnapshotCache
import com.polyforms.vinarium.shared.Wine
import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.serializer

/** One cellar of the household: a named grid, or a place that keeps its bottles without slots. */
@Serializable
data class CellarSummary(
    val id: String,
    /** Null for a primary cellar nobody named: the app names it. */
    val name: String?,
    val isPrimary: Boolean,
    /** A cellar without slots (a cupboard): no row, no column, no capacity. */
    val isOpen: Boolean = false,
    val rows: Int = 0,
    val cols: Int = 0,
    val zones: Int = 1,
    val capacity: Int = 0,
    val placedCount: Int = 0,
) {
    val displayName: String get() = name ?: L("Cave principale")

    /** Stands for the cellar in a menu or a list. */
    val symbol: String get() = if (isOpen) "bottle.pile" else "cabinet"
    val filledSymbol: String get() = if (isOpen) "bottle.pile" else "cabinet.fill"

    companion object {
        /** Told apart by name only once the household has several. */
        fun nameAmong(cellars: List<CellarSummary>, id: String?): String? =
            if (cellars.size < 2) null else cellars.firstOrNull { it.id == id }?.displayName

        fun of(fields: CellarFields) = CellarSummary(
            id = fields.id,
            name = fields.name,
            isPrimary = fields.isPrimary,
            isOpen = fields.layout == CellarLayout.OPEN,
            rows = fields.rows,
            cols = fields.cols,
            zones = fields.zones,
            capacity = fields.capacity,
            placedCount = fields.placedCount,
        )
    }
}

/** A slot of a cellar, named as it is read on it. */
data class SlotTarget(val cellarID: String, val cellarName: String, val rowLabel: String, val colLabel: Int) {
    /** "A2", as the server and the journal write it. */
    val position: String get() = "$rowLabel$colLabel"

    /** "A02", as the cave's tags read it. */
    val label: String get() = label(rowLabel, colLabel)

    companion object {
        fun label(row: String, col: Int): String = "$row${if (col < 10) "0" else ""}$col"
    }
}

/** The letter of a row, "A" for the first one. */
fun rowLetter(row: Int): String = ('A' + row).toString()

/** A cellar is read by letters: past them, its rows are not shown. */
const val LETTERED_ROWS = 26

/** One wine of the cave and where each of its bottles stands, in the cellars read. `wine` is its first bottle, the one its card opens. */
@Serializable
data class CellarCuvee(val key: String, val wine: Wine, val slots: List<CuveeSlot>)

/** One page of the cave's wines. */
data class CuveesPage(val cuvees: List<CellarCuvee>, val hasMore: Boolean)

/** What the cave shows as it opens: the household's cellars and the first page of its wines. */
data class CellarOverview(val cellars: List<CellarSummary>, val cuvees: CuveesPage)

/** The first page of wines kept on disk so a relaunch opens on it. */
@Serializable
data class CellarSnapshot(
    val cuvees: List<CellarCuvee>,
    val cellars: List<CellarSummary> = emptyList(),
    /** The cellar the wines were read in, null for every cellar. */
    val cellarID: String? = null,
    /** Every wine of the cellar is here: what is not filled is free. */
    val isComplete: Boolean = false,
)

data class CellarBottle(
    val wine: Wine,
    /** The cellar the bottle stands in. */
    val cellarID: String?,
    val rowLabel: String,
    val colLabel: Int,
    /** False in a cellar without slots: the labels are then never shown. */
    val hasSlot: Boolean = true,
) {
    val position: String get() = "$rowLabel$colLabel"
}

/** The whole grid of one cellar, as the placement and move screens draw it. */
class CellarGrid(
    /** Every cellar of the household, to switch the grid to another one. */
    val cellars: List<CellarSummary>,
    val bottles: List<CellarBottle>,
    val rows: Int,
    val cols: Int,
    /** The suggested free slot ("A2"), when it was asked for and the cellar is not full. */
    val suggestion: String? = null,
    /** The cellar keeps no slots: its size means nothing. */
    val isOpen: Boolean = false,
)

/** What the cave tab must open on, asked by the home. */
data class CaveOpening(
    /** Null for every cellar. */
    val cellarID: String? = null,
    /** The bottles step aside and only the free slots stay. */
    val freeOnly: Boolean = false,
)

/** The cellar the cave tab was left on, forgotten when the session ends. Null shows every cellar, or the only one. */
object CellarSelection {
    private val kept get() = SnapshotCache("cellar-selection", 1, String.serializer())

    fun stored(): String? = kept.read()

    fun save(cellarID: String?) = if (cellarID == null) kept.remove() else kept.write(cellarID)
}
