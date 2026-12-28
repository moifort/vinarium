package com.polyforms.vinarium.shared

import androidx.compose.foundation.layout.size
import kotlinx.serialization.Serializable

/**
 * Where a bottle stands, as it is read: a slot of a grid ("B4", "Garage · B4"), or the name of a
 * cellar that keeps no slots. The two are drawn apart: a name is never split into a row and a column.
 */
@Serializable
sealed interface BottlePlace {
    val text: String

    /** The place read out: "Position B4", or the cellar's name alone. */
    val spoken: String

    @Serializable
    data class Slot(override val text: String) : BottlePlace {
        override val spoken: String get() = L("Position %@", text)
    }

    @Serializable
    data class Cellar(override val text: String) : BottlePlace {
        override val spoken: String get() = text
    }

    companion object {
        /** A move as the journal recorded it: its slot, or the cellar's name when it kept none. */
        fun journal(position: String, hasSlot: Boolean, cellarName: String?): BottlePlace =
            if (hasSlot) Slot(position) else Cellar(cellarName ?: L("Cave principale"))
    }
}

/** The cellar a movement was recorded in, for the tag that stands before its slot. */
@Serializable
data class MovementCellar(val id: String?, val name: String) {
    /** A slot leaves its cellar in doubt once the household has several, or when the movement happened in one that is gone. */
    fun needsNaming(cellarIDs: List<String>): Boolean =
        cellarIDs.size > 1 || (id != null && cellarIDs.isNotEmpty() && id != cellarIDs.first())

    /** What a movement at `place` keeps of its cellar: a name to put before the slot, or the id that holds its tag's colour. */
    fun shown(place: BottlePlace, cellarIDs: List<String>): MovementCellar? =
        if (place is BottlePlace.Cellar || needsNaming(cellarIDs)) this else null

    /** Each movement keeps the name its cellar had that day: a rename is not a move. */
    fun isSame(other: MovementCellar): Boolean = if (id != null && other.id != null) id == other.id else name == other.name

    companion object {
        /** Only the primary cellar can go unnamed. Null when none was recorded: the slot then stands alone. */
        fun of(id: String?, name: String?): MovementCellar? =
            (name ?: if (id == null) null else L("Cave principale"))?.let { MovementCellar(id, it) }
    }
}
