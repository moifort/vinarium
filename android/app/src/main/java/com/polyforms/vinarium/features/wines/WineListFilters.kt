package com.polyforms.vinarium.features.wines

import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.SnapshotCache
import com.polyforms.vinarium.shared.WineColor
import kotlinx.serialization.Serializable
import kotlinx.serialization.serializer

/** What the wines tab opens the full list on. */
enum class WineListOpening { ALL, FAVORITES, RECOMMENDED, TASTED }

enum class WineListMode(private val key: String, private val titleKey: String, private val subtitleKey: String, val icon: String) {
    ALL("Tous", "Mes Vins", "Tous vos vins ajoutés", "wineglass"),
    FAVORITES("Favoris", "Favoris", "Vos coups de cœur", "heart.fill"),
    GIFTED("Offerts", "Offerts", "Vins qu'on vous a offerts", "gift"),
    RECOMMENDED("Conseillés", "Conseillés", "Vins recommandés par vos proches", "lightbulb");

    val label: String get() = L(key)
    val title: String get() = L(titleKey)
    val subtitle: String get() = L(subtitleKey)

    /** The status picker only makes sense on views that are not already filtered by status. */
    val supportsStatusFilter: Boolean get() = this == ALL || this == FAVORITES
}

enum class WineSort(private val key: String, val icon: String) {
    UPDATED_AT("Date de modification", "clock"), VINTAGE("Millésime", "calendar"), REGION("Région", "map"), COLOR("Couleur", "paintpalette"),
    PRICE("Prix", "eurosign.circle"), PERSON("Par personne", "person");

    val label: String get() = L(key)

    companion object {
        /**
         * Sorting by person only makes sense where every wine carries one: whoever gave the bottle
         * (gifted view) or whoever recommended it (recommended view).
         */
        fun available(mode: WineListMode): List<WineSort> =
            entries.filter { it != PERSON || mode == WineListMode.GIFTED || mode == WineListMode.RECOMMENDED }
    }
}

enum class WineStatusFilter(private val key: String, val icon: String) {
    ALL("Tous", "tray.full"), IN_CELLAR("En cave", "cabinet"), CONSUMED("Consommés", "checkmark.circle");

    val label: String get() = L(key)
}

/**
 * The view, sort and filters the wine list was left on. The list opens on the view its link names,
 * sorted the way it was left. Forgotten with the snapshots when the session ends.
 */
@Serializable
data class WineListFilters(
    val mode: WineListMode = WineListMode.ALL,
    val sort: WineSort = WineSort.UPDATED_AT,
    val descending: Boolean = true,
    val status: WineStatusFilter = WineStatusFilter.ALL,
    val color: WineColor? = null,
    val type: BeverageType? = null,
) {
    /**
     * These filters turned to the view a link opens: its sort is kept when that view has it, and no
     * filter hides part of what the link promised.
     */
    fun opened(on: WineListOpening): WineListFilters {
        val mode = when (on) {
            WineListOpening.ALL, WineListOpening.TASTED -> WineListMode.ALL
            WineListOpening.FAVORITES -> WineListMode.FAVORITES
            WineListOpening.RECOMMENDED -> WineListMode.RECOMMENDED
        }
        val keepsSort = sort in WineSort.available(mode)
        return WineListFilters(
            mode, if (keepsSort) sort else WineSort.UPDATED_AT, if (keepsSort) descending else true,
            if (on == WineListOpening.TASTED) WineStatusFilter.CONSUMED else WineStatusFilter.ALL,
        )
    }

    /** Sorting by person does not exist everywhere: the view chosen falls back to the default sort. */
    fun turned(to: WineListMode): WineListFilters = copy(mode = to, sort = if (sort in WineSort.available(to)) sort else WineSort.UPDATED_AT)

    val isNarrowed: Boolean get() = color != null || type != null || (mode.supportsStatusFilter && status != WineStatusFilter.ALL)

    /** Names the snapshot of the list under these filters: each keeps its own first page. */
    val cacheKey: String
        get() = listOf("wine-list", mode.name, sort.name, if (descending) "desc" else "asc", status.name, color?.name ?: "any", type?.name ?: "any").joinToString("-").lowercase()

    fun save() = kept.write(this)

    companion object {
        private val kept get() = SnapshotCache("wine-list-filters", 1, serializer())
        fun stored(): WineListFilters = kept.read() ?: WineListFilters()
    }
}
