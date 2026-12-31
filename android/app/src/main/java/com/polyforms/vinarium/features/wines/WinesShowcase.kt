package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.layout.size
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Moment
import com.polyforms.vinarium.shared.Strings
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.WineTint
import com.polyforms.vinarium.shared.bottle.BeverageArtwork
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelText
import com.polyforms.vinarium.shared.bottle.LabelTraits
import com.polyforms.vinarium.shared.day
import com.polyforms.vinarium.shared.folded
import com.polyforms.vinarium.shared.vineyard.VineyardAtlas
import java.text.Collator
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.util.Locale
import kotlin.math.abs
import kotlinx.serialization.Serializable

/**
 * What the last tab opens on: every drink known, kept in a cellar or tasted elsewhere, worked out
 * from the lists the server already answers (`WinesShowcase.swift`).
 */
@Serializable
data class WinesShowcase(
    val figures: Figures = Figures(),
    /** What is drunk the most: the landscape at the top and the first section follow it. */
    val mainDrink: Drink = Drink.WINE,
    /** The last two bottles received, the latest first. */
    val gifts: List<Bottle> = emptyList(),
    /** How many drinks carry each number of stars, the best first; empty levels left out. */
    val ratings: List<RatingLevel> = emptyList(),
    /** The kinds of drinks known, the most numerous first. */
    val kinds: List<Kind> = emptyList(),
    val recommended: List<Advice> = emptyList(),
    /** What was opened around this day last year, the closest day first. */
    val yearAgo: List<Memory> = emptyList(),
    val sections: List<Section> = emptyList(),
) {
    @Serializable
    data class Figures(
        /** The same wine drunk three times is one drink and three tastings. */
        val drinks: Int = 0,
        val tastings: Int = 0,
        val countries: Int = 0,
        val favorites: Int = 0,
    )

    enum class Drink {
        WINE, BEER, SPIRIT;

        companion object {
            fun of(type: BeverageType): Drink? = when (type) {
                BeverageType.WINE -> WINE
                BeverageType.BEER -> BEER
                BeverageType.SPIRIT -> SPIRIT
                else -> null
            }
        }
    }

    /** Every beverage type and wine style falls into one of these. */
    enum class Kind(private val key: String) {
        RED("Rouge"), WHITE("Blanc"), ROSE("Rosé"), SPARKLING("Bulles"), SWEET("wines.sweet"), BEER("Bières"), SPIRIT("wines.spirits"), // not a symbol
        SAKE("Saké"), CIDER("Cidre"), OTHER("Autres");

        val label: String get() = L(key)
        val id: String get() = name.lowercase()

        companion object {
            fun of(wine: Wine): Kind = when (wine.beverageType) {
                BeverageType.BEER -> BEER
                BeverageType.SPIRIT -> SPIRIT
                BeverageType.SAKE -> SAKE
                BeverageType.CIDER -> CIDER
                BeverageType.OTHER -> OTHER
                BeverageType.WINE -> when (wine.subtype) {
                    BeverageSubtype.SPARKLING -> SPARKLING
                    BeverageSubtype.SWEET, BeverageSubtype.LATE_HARVEST, BeverageSubtype.PORTO, BeverageSubtype.FORTIFIED -> SWEET
                    BeverageSubtype.VIN_JAUNE -> WHITE
                    else -> when (wine.color) {
                        WineColor.WHITE -> WHITE
                        WineColor.RED -> RED
                        WineColor.ROSE -> ROSE
                        null -> OTHER
                    }
                }
            }
        }
    }

    /** The most numerous first; what gathers the rest comes last. */
    @Serializable
    data class Section(val drink: Drink, val cards: List<Card>)

    @Serializable
    sealed interface Card {
        @Serializable
        data class Region(val region: String) : Card

        /** A country and the landscape of the vineyard drunk the most there. */
        @Serializable
        data class Country(val country: String, val vineyard: String?) : Card

        /** The countries too few to have their own card. */
        @Serializable
        data class Abroad(val vineyard: String?) : Card

        @Serializable
        data class Style(val beverage: BeverageType, val subtype: BeverageSubtype) : Card

        val name: String
            get() = when (this) {
                is Region -> region
                is Country -> country
                is Abroad -> L("Étranger")
                is Style -> if (subtype == BeverageSubtype.OTHER) L("Autres") else subtype.label(beverage)
            }

        val landscape: BeverageArtwork.Landscape?
            get() = when (this) {
                is Region -> VineyardAtlas.photo(BeverageType.WINE, null, "FR", null, region)
                is Country -> vineyardPhoto(vineyard)
                is Abroad -> vineyardPhoto(vineyard)
                is Style -> VineyardAtlas.photo(beverage, subtype, null, null, null)
            }

        private fun vineyardPhoto(id: String?) = VineyardAtlas.shipped?.let { atlas -> (atlas.entries.firstOrNull { it.id == id } ?: atlas.neutral).photo }
    }

    @Serializable
    data class RatingLevel(val stars: Int, val count: Int)

    /** What it takes to draw a bottle and name it. */
    @Serializable
    data class Bottle(
        val id: String,
        val name: String,
        val beverageType: BeverageType = BeverageType.WINE,
        val subtype: BeverageSubtype? = null,
        val color: WineColor? = null,
        val producer: String? = null,
        val vintage: Int? = null,
        val appellation: String? = null,
        val region: String? = null,
        val country: String? = null,
        val labelFamily: LabelFamily? = null,
        val labelTraits: LabelTraits? = null,
    ) {
        val style: BottleStyle get() = BottleStyle.of(id, beverageType, subtype, color, labelFamily, labelTraits, vintage)
        val labelText: LabelText get() = LabelText(producer, name, vintage, appellation, null, style.kind)
        val tint: WineTint get() = WineTint.of(beverageType, subtype, color)
        val landscape: BeverageArtwork.Landscape? get() = VineyardAtlas.photo(beverageType, subtype, country, appellation, region)

        companion object {
            fun of(wine: Wine) = Bottle(
                wine.id, wine.name, wine.beverageType, wine.subtype, wine.color, wine.domain, wine.vintage, wine.appellation, wine.region, wine.country,
                wine.labelFamily, wine.labelTraits,
            )
        }
    }

    @Serializable
    data class Advice(val bottle: Bottle, val person: String? = null, val comment: String? = null)

    @Serializable
    data class Memory(val bottle: Bottle, val date: Moment, val rating: Int? = null, val contacts: List<String> = emptyList())

    companion object {
        /**
         * How far from the same day last year a tasting may be: on the very day alone, the shelf would
         * stay empty most of the year.
         */
        const val YEAR_AGO_MARGIN = 7
        const val RAIL_LIMIT = 10

        /** Below this, a drink other than the main one has no section. */
        const val SECTION_MINIMUM = 10

        /** Below this, a foreign country joins the others. */
        const val COUNTRY_MINIMUM = 5

        /** Drinks only recommended or wished for are known by hearsay: they count nowhere but on their own shelf. */
        fun of(
            inCellar: List<Wine> = emptyList(),
            tasted: List<Wine> = emptyList(),
            favorites: List<Wine> = emptyList(),
            gifted: List<Wine> = emptyList(),
            recommended: List<Wine> = emptyList(),
            today: LocalDate = LocalDate.now(),
            atlas: VineyardAtlas? = VineyardAtlas.shipped,
        ): WinesShowcase {
            val known = distinct(tasted + favorites + gifted + inCellar)
            val byDrink = known.filter { Drink.of(it.beverageType) != null }.groupBy { Drink.of(it.beverageType)!! }
            val drinks = Drink.entries.sortedByDescending { byDrink[it]?.size ?: 0 }
            val rated = distinct((tasted + favorites).filter { it.rating != null })
            val byKind = known.groupBy(Kind::of)
            return WinesShowcase(
                figures = Figures(known.size, tasted.distinctBy { it.id }.size, known.mapNotNull { countryCode(it, atlas) }.toSet().size, distinct(favorites).size),
                mainDrink = drinks[0],
                gifts = gifted.sortedByDescending { it.createdAt }.take(2).map(Bottle::of),
                ratings = rated.mapNotNull { it.rating }.filter { it in 1..5 }.groupBy { it }.map { RatingLevel(it.key, it.value.size) }.sortedByDescending { it.stars },
                kinds = Kind.entries.filter { it in byKind }.sortedByDescending { byKind.getValue(it).size },
                recommended = recommended.sortedByDescending { it.createdAt }.take(RAIL_LIMIT)
                    .map { Advice(Bottle.of(it), it.recommendedBy.nonBlank, it.recommendationComment.nonBlank) },
                yearAgo = memories(tasted, today),
                sections = drinks.mapNotNull { drink ->
                    val wines = byDrink[drink].orEmpty()
                    if (drink != drinks[0] && wines.size < SECTION_MINIMUM) return@mapNotNull null
                    val cards = if (drink == Drink.WINE) places(wines, atlas) else styles(wines)
                    if (cards.isEmpty()) null else Section(drink, cards)
                },
            )
        }

        /** One wine per label and vintage, however many bottles of it were drunk or kept. */
        private fun distinct(wines: List<Wine>) = wines.distinctBy { listOf(it.beverageType.name, folded(it.domain ?: ""), folded(it.name), it.vintage?.toString() ?: "") }

        /**
         * The atlas's code for a wine's country, or the country as written when it knows none; without a
         * country, that of the vineyard it names.
         */
        private fun countryCode(wine: Wine, atlas: VineyardAtlas?): String? {
            wine.country.nonBlank?.let { return atlas?.countryCode(it) ?: folded(it) }
            if (wine.beverageType != BeverageType.WINE) return null
            return listOf(wine.appellation, wine.region).firstNotNullOfOrNull { text -> text?.let { atlas?.place(it) } }?.country
        }

        private fun memories(tasted: List<Wine>, today: LocalDate): List<Memory> {
            val lastYear = today.minusYears(1)
            return tasted.mapNotNull { wine ->
                val date = wine.consumedDate ?: return@mapNotNull null
                val distance = abs(ChronoUnit.DAYS.between(lastYear, date.day))
                if (distance > YEAR_AGO_MARGIN) null else distance to Memory(Bottle.of(wine), date, wine.rating, wine.contacts.orEmpty())
            }.sortedWith(compareBy<Pair<Long, Memory>> { it.first }.thenByDescending { it.second.date }).take(RAIL_LIMIT).map { it.second }
        }

        /** The French regions and the countries drunk enough, then the rest of the world. */
        private fun places(wines: List<Wine>, atlas: VineyardAtlas?): List<Card> {
            val regions = linkedMapOf<String, MutableList<Wine>>()
            val countries = linkedMapOf<String, MutableList<Wine>>()
            for (wine in wines) {
                val code = countryCode(wine, atlas) ?: continue
                if (code != "FR") countries.getOrPut(code) { mutableListOf() } += wine
                else wine.region.nonBlank?.let { regions.getOrPut(folded(it)) { mutableListOf() } += wine }
            }
            val others = countries.values.filter { it.size < COUNTRY_MINIMUM }.flatten()
            val named = regions.values.map { Card.Region(it[0].region.nonBlank ?: "") to it.size } +
                countries.filter { it.value.size >= COUNTRY_MINIMUM }.map { (code, kept) -> Card.Country(countryName(code) ?: kept[0].country ?: code, vineyard(kept, atlas)) to kept.size }
            val collator = Collator.getInstance()
            return named.sortedWith(compareByDescending<Pair<Card, Int>> { it.second }.thenBy(collator) { it.first.name }).map { it.first } +
                (if (others.isEmpty()) emptyList() else listOf(Card.Abroad(vineyard(others, atlas))))
        }

        private fun countryName(code: String): String? =
            if (code.length != 2) null
            else runCatching { Locale.Builder().setRegion(code).build().getDisplayCountry(Locale.forLanguageTag(Strings.appLanguage)) }.getOrNull()?.ifEmpty { null }

        /** The vineyard most of these wines come from, among those the atlas can show. */
        private fun vineyard(wines: List<Wine>, atlas: VineyardAtlas?): String? {
            if (atlas == null) return null
            val counts = wines.map { atlas.landscape(it.country, it.appellation, it.region).id }.filter { it != atlas.neutral.id }.groupingBy { it }.eachCount()
            return counts.keys.sorted().maxByOrNull { counts.getValue(it) }
        }

        /** The styles of these beers or spirits, the unknown ones gathered at the end. */
        private fun styles(wines: List<Wine>): List<Card> {
            val type = wines.firstOrNull()?.beverageType ?: return emptyList()
            val allowed = BeverageSubtype.allowed(type)
            val counts = wines.groupingBy { wine -> wine.subtype?.takeIf { it in allowed } ?: BeverageSubtype.OTHER }.eachCount()
            val known = allowed.filter { it != BeverageSubtype.OTHER && it in counts }.sortedByDescending { counts.getValue(it) }
            return (known + listOfNotNull(BeverageSubtype.OTHER.takeIf { it in counts })).map { Card.Style(type, it) }
        }
    }
}

private val String?.nonBlank: String? get() = this?.trim()?.ifEmpty { null }
