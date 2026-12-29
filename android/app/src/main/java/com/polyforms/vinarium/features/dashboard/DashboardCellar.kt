package com.polyforms.vinarium.features.dashboard

import com.polyforms.vinarium.features.cellar.CaveOpening
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.Moment
import kotlin.math.max
import kotlinx.serialization.Serializable

/** What one cellar holds, for the home's tiles (`DashboardCellar.swift`). */
@Serializable
data class DashboardCellar(
    val id: String,
    val name: String?,
    /** A cellar without slots: its bottles count, it has neither capacity nor free slots. */
    val isOpen: Boolean = false,
    val inventory: Inventory,
    /** Only present while the primary grid still uses the server's fallback dimensions. */
    val pendingSetup: Setup? = null,
) {
    @Serializable
    data class Setup(val id: String, val rows: Int, val cols: Int, val zones: Int)

    companion object {
        /**
         * What the free slots' tile opens for the cellar selected, null for all of them. Only the free slots
         * show when there are some beside a bottle, as the cave itself offers it.
         */
        fun caveOpening(selected: DashboardCellar?, inventory: Inventory) =
            CaveOpening(selected?.id, freeOnly = selected?.isOpen != true && inventory.occupied > 0 && inventory.free > 0)
    }

    /** Every bottle is in exactly one group. */
    enum class BottleGroup {
        RED, WHITE, ROSE, SPARKLING, UNCLASSIFIED, SPIRITS, BEERS, OTHERS;

        /** One of the four wines a cellar of wines always lists, even at zero. */
        val isMainWine: Boolean get() = this <= SPARKLING
        val isWine: Boolean get() = this <= UNCLASSIFIED
    }

    /** A line of the legend, and its arc on the ring. */
    data class LegendRow(val slot: Slot, val kind: BeverageSubtype? = null, val count: Int) {
        sealed interface Slot {
            data class Group(val group: BottleGroup) : Slot

            /** The kinds of one group, coloured by rank. */
            data class Kind(val group: BottleGroup, val rank: Int) : Slot
            data class OtherKinds(val group: BottleGroup) : Slot

            /**
             * Its place on the ring. The first kind takes its group's: from a cellar to the next, the
             * group's arc splits into its kinds instead of closing.
             */
            val arc: Slot get() = if (this is Kind && rank == 0) Group(group) else this

            companion object {
                /** Every place on the ring, in order: an arc keeps its place from a cellar to the next. */
                val ring: List<Slot> = BottleGroup.entries.flatMap { group ->
                    if (group != BottleGroup.SPIRITS && group != BottleGroup.BEERS) listOf(Group(group))
                    else listOf(Group(group)) + (1 until MAX_DETAILED).map { Kind(group, it) } + OtherKinds(group)
                }
            }
        }

        companion object {
            /** A cellar without wine shows at most this many rows, what its neighbours hold. */
            const val MAX_DETAILED = 5
        }
    }

    @Serializable
    data class Inventory(
        val capacity: Int = 0,
        /** The slots a bottle fills. */
        val occupied: Int = 0,
        /** The bottles of the cellars without slots, never set against the capacity. */
        val slotless: Int = 0,
        val bottles: Map<BottleGroup, Int> = emptyMap(),
        /** How many of the spirits and beers are of each known kind. */
        val kinds: Map<BeverageSubtype, Int> = emptyMap(),
        val vintages: Map<Int, Int> = emptyMap(),
        /** When the newest bottle joined the collection; a move keeps that date. */
        val lastAddedAt: Moment? = null,
    ) {
        val free: Int get() = max(0, capacity - occupied)
        val bottleCount: Int get() = bottles.values.sum()

        /**
         * The main wines, then what the cellar holds of the rest. Without any wine the legend has
         * room: it tells the spirits apart by kind, or the beers when alone.
         */
        val legend: List<LegendRow>
            get() {
                val held = BottleGroup.entries.filter { count(it) > 0 }
                val hasWine = held.any { it.isWine }
                val detailed = if (hasWine) null else listOf(BottleGroup.SPIRITS, BottleGroup.BEERS).firstOrNull { it in held }
                return BottleGroup.entries.flatMap { group ->
                    val count = count(group)
                    when {
                        group == detailed -> detail(group, count, LegendRow.MAX_DETAILED - (held.size - 1))
                        count > 0 || (group.isMainWine && (held.isEmpty() || hasWine)) -> listOf(LegendRow(LegendRow.Slot.Group(group), count = count))
                        else -> emptyList()
                    }
                }
            }

        private fun count(group: BottleGroup) = bottles[group] ?: 0

        /**
         * The kinds of a group, the most bottles first, and one row for those that do not fit or whose
         * kind is unknown. No known kind at all leaves the group whole.
         */
        private fun detail(group: BottleGroup, count: Int, rows: Int): List<LegendRow> {
            val type = if (group == BottleGroup.BEERS) BeverageType.BEER else BeverageType.SPIRIT
            var known = BeverageSubtype.allowed(type).filter { it != BeverageSubtype.OTHER }.map { it to (kinds[it] ?: 0) }.filter { it.second > 0 }.sortedByDescending { it.second }
            if (known.isEmpty()) return listOf(LegendRow(LegendRow.Slot.Group(group), count = count))
            val hasUnknown = known.sumOf { it.second } < count
            if (known.size + (if (hasUnknown) 1 else 0) > rows) known = known.take(rows - 1)
            val rest = count - known.sumOf { it.second }
            return known.mapIndexed { rank, (kind, bottles) -> LegendRow(LegendRow.Slot.Kind(group, rank), kind, bottles) } +
                if (rest > 0) listOf(LegendRow(LegendRow.Slot.OtherKinds(group), count = rest)) else emptyList()
        }

        companion object {
            fun combined(cellars: List<DashboardCellar>): Inventory = cellars.map { it.inventory }.fold(Inventory()) { sum, one ->
                Inventory(
                    sum.capacity + one.capacity, sum.occupied + one.occupied, sum.slotless + one.slotless,
                    merged(sum.bottles, one.bottles), merged(sum.kinds, one.kinds), merged(sum.vintages, one.vintages),
                    listOfNotNull(sum.lastAddedAt, one.lastAddedAt).maxOrNull(),
                )
            }

            private fun <K> merged(first: Map<K, Int>, second: Map<K, Int>): Map<K, Int> = (first.keys + second.keys).associateWith { (first[it] ?: 0) + (second[it] ?: 0) }
        }
    }
}
