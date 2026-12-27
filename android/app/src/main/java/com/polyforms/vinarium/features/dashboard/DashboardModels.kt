package com.polyforms.vinarium.features.dashboard

import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Moment
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.WineTint
import com.polyforms.vinarium.shared.bottle.BeverageArtwork
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelText
import com.polyforms.vinarium.shared.bottle.LabelTraits
import com.polyforms.vinarium.shared.compact
import com.polyforms.vinarium.shared.day
import com.polyforms.vinarium.shared.folded
import com.polyforms.vinarium.shared.vineyard.VineyardAtlas
import java.time.LocalDate
import java.time.format.TextStyle
import java.time.temporal.ChronoUnit
import java.util.Locale
import kotlin.math.max
import kotlinx.serialization.Serializable

/** All the home shows, as its snapshot keeps it (`DashboardModels.swift`). */
@Serializable
data class DashboardData(
    val bottleCount: Int = 0,
    /** Every ready bottle and every favourite, the two lists below being capped. */
    val readyCount: Int = 0,
    val favoriteCount: Int = 0,
    val totalValue: Double = 0.0,
    val cellars: List<DashboardCellar> = emptyList(),
    /** The wines ready to open, those due soonest first, as many as the carousel's dots stay readable for. */
    val featured: List<DashboardWine> = emptyList(),
    val tastings: List<DashboardWine> = emptyList(),
    /** The latest moves, each on its own even when the same wine moved more than once. */
    val recent: List<HistoryEvent> = emptyList(),
    val favorites: List<DashboardWine> = emptyList(),
) {
    /** Nothing in the cellar and nothing to show yet: no bottle, no move, no favourite. */
    val isEmptyCellar: Boolean get() = bottleCount == 0 && featured.isEmpty() && tastings.isEmpty() && recent.isEmpty() && favorites.isEmpty()

    /** A favourite added or taken off at once, before the reload the change asks for answers: the heart, the figure and the shelf. */
    fun marking(id: String, isFavorite: Boolean): DashboardData {
        val wine = featured.firstOrNull { it.id == id }?.takeIf { it.isFavorite != isFavorite } ?: return this
        fun List<DashboardWine>.marked() = map { if (it.id == id) it.copy(isFavorite = isFavorite) else it }
        val others = favorites.filter { it.id != id }
        return copy(
            favoriteCount = max(0, favoriteCount + if (isFavorite) 1 else -1), featured = featured.marked(), tastings = tastings.marked(),
            favorites = if (isFavorite) listOf(wine.copy(isFavorite = true)) + others else others,
        )
    }
}

/** A wine of the home: a card of the carousel, or one of its two shelves. */
@Serializable
data class DashboardWine(
    val id: String,
    val name: String,
    val beverageType: BeverageType = BeverageType.WINE,
    val subtype: BeverageSubtype? = null,
    val producer: String? = null,
    val color: WineColor? = null,
    val vintage: Int? = null,
    val estimatedPrice: Double? = null,
    val isFavorite: Boolean = false,
    val tastingDate: Moment? = null,
    val rating: Int? = null,
    val labelFamily: LabelFamily? = null,
    /** The real label as the scan read it, absent for a wine never scanned. */
    val labelTraits: LabelTraits? = null,
    val appellation: String? = null,
    val region: String? = null,
    val country: String? = null,
    val classification: String? = null,
    /** The slot of this wine, or of an identical bottle; null when none is stored. */
    val position: String? = null,
    /** False in a cellar without slots, then named. */
    val hasSlot: Boolean = true,
    val cellarID: String? = null,
    /** Null for a primary cellar nobody named. */
    val cellarName: String? = null,
    /** The size of that cellar's grid, to draw where the bottle stands in it. */
    val cellarRows: Int? = null,
    val cellarCols: Int? = null,
    /** The household has other cellars: the slot alone leaves the place in doubt. */
    val hasMultipleCellars: Boolean = false,
    val urgent: Boolean = false,
    val drinkUntil: Int? = null,
    /** How many identical bottles the cellars hold. */
    val stock: Int? = null,
) {
    val style: BottleStyle get() = BottleStyle.of(id, beverageType, subtype, color, labelFamily, labelTraits, vintage)
    val labelText: LabelText get() = LabelText(Wine.overline(producer, name), name, vintage, appellation, classification, style.kind)
    val tint: WineTint get() = WineTint.of(beverageType, subtype, color)

    /** The same photograph as on the wine's page. */
    val photo: BeverageArtwork.Landscape? get() = VineyardAtlas.photo(beverageType, subtype, country, appellation, region)
    val cellarDisplayName: String? get() = cellarName?.ifEmpty { null } ?: if (cellarRows == null) null else L("Cave principale")

    /** "Château Margaux · 2015" for a wine, "Cidre · Bretagne" for another drink. */
    val subtitle: String?
        get() {
            if (beverageType == BeverageType.WINE) return joined(Wine.domain(producer, name), vintage?.toString())
            val origin = listOfNotNull(region, country).map { it.trim() }.firstOrNull { it.isNotEmpty() }
            return joined(beverageType.kindLabel(subtype), origin)
        }

    /** The slot as a row and a column counted from zero, "B4" being the second row's fourth; null when the position does not read as one. */
    val slot: Pair<Int, Int>?
        get() {
            val letter = position?.firstOrNull()?.takeIf { it in 'A'..'Z' } ?: return null
            val column = position.drop(1).toIntOrNull()?.takeIf { it >= 1 } ?: return null
            return letter - 'A' to column - 1
        }

    /** The wine's state: the year to open it by when time runs short. */
    val stateText: String get() = if (urgent && drinkUntil != null) L("À ouvrir avant %@", drinkUntil.toString()) else L("Prêt à déguster")

    /** "Rouge", "Whisky", "Bière". */
    val kindText: String get() = subtype?.label ?: (if (beverageType == BeverageType.WINE) color?.label else null) ?: beverageType.label

    /** The favourites' line: the vintage, then the domain, the appellation or the kind, never a word the name already says. */
    val vintageFirstSubtitle: String?
        get() = joined(vintage?.toString(), listOf(producer, appellation, kindText).mapNotNull { it?.trim()?.ifEmpty { null } }.firstOrNull { folded(it) != folded(name) })

    fun tastingSubtitle(spoken: Boolean = false, today: LocalDate = LocalDate.now()): String? = joined(vintage?.toString(), tastingDate?.let { dayLabel(it.day, spoken, today) })

    /** The price on the tag, null when the wine has none. */
    val priceTag: String? get() = estimatedPrice?.takeIf { it.isFinite() && it > 0 }?.let { Money.formatted(it, 0) }

    private fun joined(vararg parts: String?): String? = parts.filterNotNull().ifEmpty { null }?.joinToString(" · ")
}

/** "Auj.", "Hier", "Mardi", "12 déc"; read out, nothing is abbreviated. */
internal fun dayLabel(day: LocalDate, spoken: Boolean, today: LocalDate = LocalDate.now()): String {
    val locale = Locale.getDefault()
    return when (ChronoUnit.DAYS.between(day, today)) {
        0L -> if (spoken) L("Aujourd’hui") else L("Auj.")
        1L -> L("Hier")
        in 2L..6L -> day.dayOfWeek.getDisplayName(TextStyle.FULL_STANDALONE, locale).replaceFirstChar { it.titlecase(locale) }
        else -> day.compact((if (spoken) "dMMMM" else "dMMM") + if (day.year == today.year) "" else "y", locale)
    }
}
