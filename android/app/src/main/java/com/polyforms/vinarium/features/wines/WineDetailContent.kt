package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.layout.size
import androidx.compose.runtime.getValue
import androidx.compose.ui.graphics.Color
import com.polyforms.vinarium.features.cellar.CellarStock
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.CuveeSlot
import com.polyforms.vinarium.graphql.type.Plan
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineTint
import com.polyforms.vinarium.shared.bottle.BeverageArtwork
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelText
import com.polyforms.vinarium.shared.bottle.artworkColor
import com.polyforms.vinarium.shared.compactDay
import com.polyforms.vinarium.shared.day
import com.polyforms.vinarium.shared.spokenDay
import com.polyforms.vinarium.shared.vineyard.VineyardAtlas
import java.text.NumberFormat
import java.time.Instant

/** Everything the page draws, already worded: the screen maps the wine to it (`WineDetailPage.Content`). */
data class WineDetailContent(
    val hero: Hero,
    /** Before the page's own request answers, only what the tapped row knew is drawn; once it answers, the rest settles in. */
    val phase: Phase = Phase.LOADED,
    val slot: Slot? = null,
    /** Null, no price box: a beer, a bottle gone, or a single price so far. */
    val priceTrend: PriceTrend? = null,
    val facts: List<WineFact> = emptyList(),
    /** Who shared the bottle. */
    val company: List<TastingCompanion> = emptyList(),
    /** The bottle's life, oldest first, ending on the present. */
    val timeline: List<StoryStep> = emptyList(),
    val recommendation: Recommendation? = null,
    val placeName: String? = null,
    val place: TastingPlace? = null,
    /** What each person thinks of the bottle, oldest first. */
    val opinions: List<WineOpinion> = emptyList(),
    val ownerName: String? = null,
    val attachments: List<BeverageAttachment> = emptyList(),
    val addedAttachmentID: String? = null,
    /** A housemate can edit their own tasting but not the bottle or its files. */
    val canEdit: Boolean = false,
    val giver: TastingCompanion? = null,
    val isUploading: Boolean = false,
) {
    enum class Phase { LOADING, HYDRATING, FAILED, LOADED }

    /** Where the wine stands: every cellar holding a bottle of it, the bottle's own first. */
    data class Slot(/** "En cave depuis 3 mois". */ val status: String?, val stocks: List<CellarStock>)

    data class Recommendation(val person: TastingCompanion?, val comment: String?)

    /** The viewer's own comment, the one the composer rewrites. */
    val myComment: String? get() = opinions.firstOrNull { it.isMine }?.comment
    val hasLocation: Boolean get() = place != null || !placeName.isNullOrEmpty()

    fun people(target: PeopleTarget): List<TastingCompanion> = when (target) {
        PeopleTarget.GIVER -> listOfNotNull(giver)
        PeopleTarget.COMPANY -> company
    }

    /** The landscape, the bottle and the words under it. */
    data class Hero(
        val style: BottleStyle,
        val text: LabelText,
        val swatch: Color,
        /** The landscape for the wine's origin or the drink's style; null while the origin is not known. */
        val photo: BeverageArtwork.Landscape?,
        val name: String,
        /** "Château Margaux · 2015". */
        val subtitle: String?,
        /** "Rouge · Margaux, Bordeaux": the colour and where it comes from. */
        val origin: String?,
        /** The rating and the actions only make sense while the bottle stands in the cellar. */
        val isInCellar: Boolean,
        val rating: Int?,
        val isFavorite: Boolean,
    ) {
        companion object {
            /** From the loaded wine or from the row it was tapped on: one path, so the bottle and its words do not move. */
            fun of(wine: WineDetail, knowsOrigin: Boolean = true): Hero {
                val isWine = wine.beverageType == BeverageType.WINE
                val kind = if (isWine) wine.subtype?.label(BeverageType.WINE) ?: wine.color?.label else wine.beverageType.kindLabel(wine.subtype)
                // "Margaux, Bordeaux": the appellation, then the region when it says more.
                val place = listOfNotNull(wine.appellation, wine.region ?: wine.country).distinct().joinToString(", ")
                val style = BottleStyle.of(wine.id, wine.beverageType, wine.subtype, wine.color, wine.labelFamily, wine.labelTraits, wine.vintage)
                return Hero(
                    style = style,
                    text = LabelText(Wine.overline(wine.domain, wine.name), wine.name, wine.vintage, wine.appellation, wine.classification, kind.takeIf { !isWine }),
                    swatch = style.template?.swatch?.let { Color(artworkColor(it) or (0xFF shl 24)) } ?: WineTint.of(wine.beverageType, wine.subtype, wine.color).swatch,
                    photo = if (!isWine || knowsOrigin) VineyardAtlas.photo(wine.beverageType, wine.subtype, wine.country, wine.appellation, wine.region) else null,
                    name = wine.name,
                    subtitle = listOfNotNull(Wine.domain(wine.domain, wine.name), wine.vintage?.toString()).joinToString(" · ").ifEmpty { null },
                    origin = listOfNotNull(kind, place.ifEmpty { null }).joinToString(" · ").ifEmpty { null },
                    isInCellar = wine.isInCellar, rating = wine.consumption?.rating, isFavorite = wine.consumption?.isFavorite == true,
                )
            }
        }
    }

    companion object {
        /** The whole page, once the wine has answered. */
        fun of(
            wine: WineDetail,
            cellars: List<CellarSummary>,
            photos: Map<String, Thumbnail> = emptyMap(),
            peoplePhotos: WineContactPhotos = WineContactPhotos(),
            isUploading: Boolean = false,
            addedAttachmentID: String? = null,
            now: Instant = Instant.now(),
        ): WineDetailContent {
            val giver = wine.acquisition?.giver
            val portraits = peoplePhotos.matching(giver, wine.recommendation?.recommenderName)
            return WineDetailContent(
                hero = Hero.of(wine),
                slot = wine.cellar?.let { cellar -> Slot(cellar.dateIn?.let { WineStory.timeInCellar(it, now) }, stocks(wine, cellars)) },
                priceTrend = wine.priceTrend.takeIf { wine.isInCellar },
                facts = facts(wine),
                company = wine.consumption?.contacts.orEmpty().map { TastingCompanion(it, photos[it]) },
                timeline = WineStory(wine, cellars, now).steps,
                recommendation = wine.recommendation?.let { said ->
                    Recommendation(said.recommenderName?.ifEmpty { null }?.let { TastingCompanion(it, portraits.recommender?.thumbnail) }, said.comment?.ifEmpty { null })
                },
                placeName = wine.placeName, place = wine.place, opinions = wine.opinions, ownerName = wine.ownerName, attachments = wine.attachments,
                addedAttachmentID = addedAttachmentID, canEdit = wine.isMine, giver = giver?.let { TastingCompanion(it, portraits.giver?.thumbnail) },
                isUploading = isUploading,
            )
        }

        /** The page before its own request answers, from what the tapped row knew. */
        fun opening(preview: WinePreview, cellars: List<CellarSummary>, isLoading: Boolean): WineDetailContent {
            val wine = preview.wine
            val knowsOrigin = wine.appellation != null || wine.region != null || wine.country != null
            if (!preview.hasFacts) return WineDetailContent(Hero.of(wine, knowsOrigin), if (isLoading) Phase.LOADING else Phase.FAILED)
            // Neither the story nor the opinions are known yet: they settle in under the facts.
            return of(wine, cellars).copy(hero = Hero.of(wine, knowsOrigin), phase = Phase.HYDRATING, timeline = emptyList())
        }

        /**
         * Key figures share the top band (up to 3), identity and origin pair up, grapes span the whole
         * width, and cellar and ownership facts close on their own rows.
         */
        private fun facts(wine: WineDetail): List<WineFact> = buildList {
            fun fact(title: String, value: String?, id: String, size: WineFact.Size = WineFact.Size.HALF) {
                if (!value.isNullOrEmpty()) add(WineFact(id, title, value, size = size))
            }
            fact(L("Millésime"), wine.vintage?.toString(), "vintage", WineFact.Size.COMPACT)
            fact(L("Alcool"), wine.alcoholContent?.let { "${NumberFormat.getNumberInstance().apply { maximumFractionDigits = 1 }.format(it)} %" }, "alcohol", WineFact.Size.COMPACT)
            fact(L("Prix"), wine.shownPrice?.let(Money::glued), "price", WineFact.Size.COMPACT)
            fact(wine.beverageType.producerLabel, wine.domain, "producer")
            fact(L("Cuvée"), wine.cuvee, "cuvee")
            fact(L("Appellation"), wine.appellation, "appellation")
            fact(L("Classification"), wine.classification, "classification")
            fact(L("Région"), wine.region, "region")
            fact(L("Pays"), wine.country, "country")
            fact(L("Cépages"), wine.grapeVarieties.joinToString(", "), "grapes", WineFact.Size.WIDE)
            var startsRow = true
            fun ofCellar(title: String, value: String?, id: String, spoken: String? = null) {
                if (value.isNullOrEmpty()) return
                add(WineFact(id, title, value, spoken, startsRow = startsRow))
                startsRow = false
            }
            // A gift's inferred receipt day belongs only in history. Keep a purchase date if one was entered.
            val acquisition = wine.acquisition
            val purchased = (if (acquisition?.giver == null) acquisition?.date else wine.purchaseDate)?.day
            val since = wine.cellar?.dateIn?.day
            ofCellar(L("Propriétaire"), wine.ownerName, "owner")
            ofCellar(L("Date d'achat"), purchased?.compactDay, "purchaseDate", purchased?.spokenDay)
            ofCellar(L("Entrée le"), since?.compactDay, "dateIn", since?.spokenDay)
        }

        /**
         * Every cellar holding a bottle of the wine, the bottle's own first, then in the household's
         * order. Before the server lists the wine's bottles, the bottle alone.
         */
        fun stocks(wine: WineDetail, cellars: List<CellarSummary>): List<CellarStock> {
            val cellar = wine.cellar ?: return emptyList()
            val own = cellar.cellarID ?: cellars.firstOrNull()?.id ?: ""
            fun summary(id: String) = cellars.firstOrNull { it.id == id } ?: cellars.singleOrNull()
            fun name(id: String) = summary(id)?.name?.ifEmpty { null } ?: CellarSummary.nameAmong(cellars, id) ?: L("Cave")
            val slots = wine.cuveeSlots.ifEmpty {
                if (cellar.rowIndex == null || cellar.colIndex == null) emptyList()
                else listOf(CuveeSlot(wine.id, own, cellar.rowIndex, cellar.colIndex, cellar.row, cellar.col, cellar.hasSlot))
            }
            if (slots.isEmpty()) {
                return listOf(
                    if (cellar.hasSlot) CellarStock(own, name(own), 1, CellarStock.Plan.Pin, listOf(cellar.position))
                    else CellarStock(own, name(own), 1, CellarStock.Plan.Open, emptyList()),
                )
            }
            val byCellar = slots.groupBy { it.cellarID }
            val order = (listOf(own) + cellars.map { it.id }).distinct()
            return (order.filter { it in byCellar } + byCellar.keys.filter { it !in order }.sorted()).map { id ->
                CellarStock.of(id, name(id), summary(id)?.rows ?: 0, summary(id)?.cols ?: 0, byCellar.getValue(id))
            }
        }
    }
}

/** One tile of what a wine is. */
data class WineFact(
    val id: String,
    /** Already localised: the screen words it, the producer's title by beverage. */
    val title: String,
    /** Null for a fact still unknown. */
    val value: String?,
    /** The value read out, when it is abbreviated. */
    val spoken: String? = null,
    val size: Size = Size.HALF,
    /** Forces a new row before this tile, so unrelated themes never pair up. */
    val startsRow: Boolean = false,
) {
    enum class Size {
        /** A short figure: up to three side by side in one row. */
        COMPACT,

        /** Two to a row. */
        HALF,

        /** A row of its own. */
        WIDE,
    }

    companion object {
        /**
         * Compact figures up to three across, wide values alone, and paired tiles two at a time. An odd
         * run gives the full row to its first tile instead of leaving a short trailing fact alone.
         */
        fun rows(facts: List<WineFact>): List<List<WineFact>> {
            val rows = mutableListOf<List<WineFact>>()
            var compact = listOf<WineFact>()
            var half = listOf<WineFact>()
            fun flushCompact() {
                if (compact.isNotEmpty()) rows += compact
                compact = emptyList()
            }
            fun flushHalf() {
                if (half.size % 2 == 1) rows += listOf(half.first())
                rows += half.drop(half.size % 2).chunked(2)
                half = emptyList()
            }
            for (fact in facts) {
                if (fact.startsRow) {
                    flushCompact()
                    flushHalf()
                }
                when (fact.size) {
                    Size.COMPACT -> {
                        flushHalf()
                        compact = compact + fact
                        if (compact.size == 3) flushCompact()
                    }
                    Size.HALF -> {
                        if (compact.size == 1) {
                            half = half + compact
                            compact = emptyList()
                        } else flushCompact()
                        half = half + fact
                    }
                    Size.WIDE -> {
                        flushCompact()
                        flushHalf()
                        rows += listOf(fact)
                    }
                }
            }
            flushCompact()
            flushHalf()
            return rows
        }
    }
}

/** Whom the people sheet names. */
enum class PeopleTarget(private val key: String, val role: PersonRole) {
    GIVER("Offert par", PersonRole.GIVER), COMPANY("Dégusté avec", PersonRole.COMPANION);

    val title: String get() = L(key)
}

/** What the page asks its screen for. */
sealed interface WineAction {
    data object RemoveFromCellar : WineAction
    data class Rate(val stars: Int) : WineAction
    data object Move : WineAction
    data object ShowPrice : WineAction
    data object Edit : WineAction
    data object ShowLocation : WineAction
    data object EditLocation : WineAction
    data object EditRecommendation : WineAction
    data class AddPeople(val target: PeopleTarget) : WineAction
    data object AddAttachment : WineAction
    data class OpenAttachment(val attachment: BeverageAttachment) : WineAction
    data class DeleteAttachment(val attachment: BeverageAttachment) : WineAction
}
