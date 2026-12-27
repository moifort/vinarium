package com.polyforms.vinarium.shared

import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.outlined.Map
import androidx.compose.runtime.key
import androidx.compose.ui.graphics.Color
import kotlinx.coroutines.flow.map
import kotlinx.serialization.builtins.MapSerializer
import kotlinx.serialization.serializer

/**
 * The colour of a cellar's tag, kept through additions, deletions, renames and cold starts: only new
 * ids are assigned one, and the snapshot never holds a name (`CellarTag.swift`).
 */
object CellarTagPalette {
    // The four core colours come first. A household counts up to ten cellars.
    private val palette = listOf(
        0xFFA75416, 0xFF087567, 0xFF7952AD, 0xFF2666A3, 0xFF9E4467, 0xFF506D2E, 0xFF55539C, 0xFF98513A, 0xFF336C7B, 0xFF725F28,
    ).map(::Color)
    private val cache by lazy { SnapshotCache("cellar-tag-colors", 1, serializer<Map<String, Int>>()) }
    private var slots: Map<String, Int>? = null

    /** The household's cellars last read, by id and name: whoever reads them hands them here. */
    var cellars: Map<String, String> = emptyMap()

    @Synchronized
    fun color(cellarID: String?, name: String): Color {
        val id = cellarID ?: cellars.entries.firstOrNull { it.value == name }?.key ?: return palette[preferred(name)]
        val known = slots ?: cache.read().orEmpty()
        val assigned = assign(known, cellars.keys + id)
        slots = assigned
        if (assigned != known) cache.write(assigned)
        return palette.getOrNull(assigned[id] ?: -1) ?: palette[preferred(id)]
    }

    /** Every active cellar given a slot, the ones that have one keeping it. */
    internal fun assign(known: Map<String, Int>, active: Set<String>): Map<String, Int> {
        val result = known.toMutableMap()
        // Older, deleted cellars may still appear in the journal: their colours are reused only once
        // the active cellars need all ten.
        var used = known.values.toMutableSet()
        for (key in active.filter { it !in known }.sorted()) {
            if (used.size >= palette.size) used = active.mapNotNull(result::get).toMutableSet()
            val start = preferred(key)
            val slot = palette.indices.map { (start + it) % palette.size }.firstOrNull { it !in used } ?: start
            result[key] = slot
            used += slot
        }
        return result
    }

    @Synchronized
    fun clear() {
        slots = null
        cellars = emptyMap()
        cache.remove()
    }

    /** FNV-1a: the same at each launch and on both phones. */
    private fun preferred(key: String): Int {
        val hash = key.lowercase().encodeToByteArray().fold(2_166_136_261u) { sum, byte -> (sum xor byte.toUByte().toUInt()) * 16_777_619u }
        return ((hash xor (hash shr 6)) % 4u).toInt()
    }
}
