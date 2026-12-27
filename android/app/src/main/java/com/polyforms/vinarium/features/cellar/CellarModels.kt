package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.graphql.fragment.CellarFields
import com.polyforms.vinarium.graphql.type.CellarLayout
import com.polyforms.vinarium.shared.L

/** One cellar of the household: a named grid, or a place that keeps its bottles without slots. */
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
    val filledSymbol: String get() = if (isOpen) "bottle.pile" else "cabinet.fill"

    companion object {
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
