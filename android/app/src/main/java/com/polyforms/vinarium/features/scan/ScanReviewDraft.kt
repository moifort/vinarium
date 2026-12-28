package com.polyforms.vinarium.features.scan

import com.polyforms.vinarium.features.wines.RecommendationEntry
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.TastingEntry
import com.polyforms.vinarium.features.wines.TastingPlace
import com.polyforms.vinarium.features.wines.WineContactPhotos
import com.polyforms.vinarium.features.wines.WineDetail
import com.polyforms.vinarium.features.wines.WineFact
import com.polyforms.vinarium.features.wines.names
import com.polyforms.vinarium.graphql.type.AddBeverageInput
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.asOptional
import com.polyforms.vinarium.shared.bottle.LabelTraits
import com.polyforms.vinarium.shared.day
import java.text.NumberFormat
import java.time.Instant
import java.time.LocalDate
import java.util.Locale

/**
 * Everything the review page holds between the scan and the save, as typed: the bottle's facts, then
 * what was said of it. One value, so the page, the sheet that corrects a few facts and the web search
 * all work on the same thing.
 */
data class ScanReviewDraft(
    val name: String,
    val beverageType: BeverageType = BeverageType.WINE,
    val color: WineColor = WineColor.RED,
    val subtype: BeverageSubtype? = null,
    val producer: String = "",
    val cuvee: String = "",
    val vintage: String = "",
    val appellation: String = "",
    val region: String = "",
    val country: String = "",
    val classification: String = "",
    val grapes: String = "",
    val alcohol: String = "",
    /** Typed and shown in the person's currency. */
    val price: String = "",
    val drinkFrom: String = "",
    val drinkUntil: String = "",
    /** A wine case rather than a bottle. */
    val isCase: Boolean = false,
    /** The bottles to add: one, or those of the case; null until the reader says how many. */
    val bottles: Int? = 1,
    val isFavorite: Boolean = false,
    val rating: Int = 0,
    val tastingDate: Instant = Instant.now(),
    val company: List<TastingCompanion> = emptyList(),
    val tastingNotes: String = "",
    val location: TastingPlace? = null,
    val giver: TastingCompanion? = null,
    val recommender: TastingCompanion? = null,
    val recommendationComment: String = "",
) {
    /** One fact of the bottle, as the page asks for it to be corrected. */
    enum class Field(private val key: String, val symbol: String, private val isWineOnly: Boolean = false) {
        NAME("Nom", "wineglass"), BEVERAGE_TYPE("Type", "square.grid.2x2"), COLOR("Couleur", "paintpalette", true), SUBTYPE("Sous-type", "tag"),
        PRODUCER("", "building.2"), CUVEE("Cuvée", "signature", true), VINTAGE("Millésime", "calendar"), APPELLATION("Appellation", "seal", true),
        REGION("Région", "map"), COUNTRY("Pays", "globe.europe.africa"), CLASSIFICATION("Classification", "rosette", true), GRAPES("Cépages", "leaf", true),
        ALCOHOL("Alcool", "drop"), PRICE("Prix", "eurosign.circle"), DRINK_FROM("À partir de", "hourglass.bottomhalf.filled", true),
        DRINK_UNTIL("Jusqu'à", "hourglass.tophalf.filled", true);

        fun applies(type: BeverageType): Boolean = if (this == PRICE) type.showsPrice else type == BeverageType.WINE || !isWineOnly

        fun label(type: BeverageType): String = if (this == PRODUCER) type.producerLabel else L(key)
    }

    val isWine: Boolean get() = beverageType == BeverageType.WINE

    /** Whether a tasting was started: its date only matters, and shows, from then on. */
    val hasTasting: Boolean get() = rating > 0 || isFavorite || company.isNotEmpty() || tastingNotes.isNotEmpty() || tastingDate.day != LocalDate.now()

    /** Another kind of drink: a subtype it does not have goes. */
    fun withType(type: BeverageType) = copy(beverageType = type).settled()

    /** A subtype the picker does not know would make its choice silently empty. */
    private fun settled() = if (subtype != null && subtype !in BeverageSubtype.allowed(beverageType)) copy(subtype = null) else this

    // What arrives after the page opened

    /** The same reading completed by the web. What the label itself said of the producer, the cuvée, the alcohol and the price stands. */
    fun enriched(web: BeverageEnrichment): ScanReviewDraft {
        fun over(mine: String, found: String?) = found?.ifEmpty { null } ?: mine
        fun under(mine: String, found: String?) = mine.ifEmpty { found.orEmpty() }
        return copy(
            producer = under(producer, web.domain), cuvee = under(cuvee, web.cuvee), alcohol = under(alcohol, web.alcoholContent?.let(::alcoholText)),
            price = under(price, web.estimatedPrice?.let(Money::editableText)), appellation = over(appellation, web.appellation), region = over(region, web.region),
            country = over(country, web.country), classification = over(classification, web.classification), grapes = over(grapes, web.grapeVarieties.joinToString(", ")),
            drinkFrom = over(drinkFrom, web.drinkFrom?.toString()), drinkUntil = over(drinkUntil, web.drinkUntil?.toString()), subtype = web.subtype ?: subtype,
        ).settled()
    }

    /** Follows a reading that changed under the person's hands: a value still as `old` had it takes the one of `new`, a value they changed stays theirs. */
    fun rebase(old: ScanReviewDraft, new: ScanReviewDraft): ScanReviewDraft {
        fun <T> carry(value: (ScanReviewDraft) -> T): T = if (value(this) == value(old)) value(new) else value(this)
        return copy(
            producer = carry { it.producer }, cuvee = carry { it.cuvee }, alcohol = carry { it.alcohol }, price = carry { it.price }, appellation = carry { it.appellation },
            region = carry { it.region }, country = carry { it.country }, classification = carry { it.classification }, grapes = carry { it.grapes },
            drinkFrom = carry { it.drinkFrom }, drinkUntil = carry { it.drinkUntil }, subtype = carry { it.subtype }, location = carry { it.location },
        ).settled()
    }

    // What is drawn

    /** What the bottle, its label and its landscape are drawn from. */
    fun look(traits: LabelTraits?): WineDetail {
        fun known(text: String) = text.ifEmpty { null }
        return WineDetail(
            // The bottle has no id yet: a steady one keeps its glass and label while its facts are corrected.
            id = "scan", name = name, beverageType = beverageType, color = if (isWine) color else null, subtype = subtype, domain = known(producer), vintage = vintage.toIntOrNull(),
            appellation = if (isWine) known(appellation) else null, region = known(region), country = known(country),
            classification = if (isWine) known(classification) else null, labelTraits = traits,
        )
    }

    /** "Rouge · Languedoc · France". */
    val origin: String
        get() = listOf(if (isWine) subtype?.label(BeverageType.WINE) ?: color.label else beverageType.kindLabel(subtype), region, country).filter(String::isNotEmpty).joinToString(" · ")

    /** "2016 · Pays d'Hérault", under the name while the bottles are placed. */
    val placeDetails: String get() = listOf(vintage, appellation.ifEmpty { region }).filter(String::isNotEmpty).joinToString(" · ").ifEmpty { origin }

    /** "13,5 %", "13 %" for a round degree. */
    private val alcoholLabel: String? get() = Money.number(alcohol)?.let { "${NumberFormat.getNumberInstance().apply { maximumFractionDigits = 1 }.format(it)} %" }
    private val priceLabel: String? get() = Money.number(price)?.let { Money.glued(Money.toEur(it)) }

    /** "2023 à 2036", or the one end that is known. */
    private val windowLabel: String?
        get() = when {
            drinkFrom.isNotEmpty() && drinkUntil.isNotEmpty() -> L("%@ à %@", drinkFrom, drinkUntil)
            drinkFrom.isNotEmpty() -> L("Dès %@", drinkFrom)
            drinkUntil.isNotEmpty() -> L("Jusqu'en %@", drinkUntil)
            else -> null
        }

    /** Every fact, the ones worth checking first at the top: nothing is folded away, or a bottle would be added without a word on what the scan did not find. */
    val facts: List<WineFact>
        get() {
            fun fact(field: Field, value: String?, size: WineFact.Size = WineFact.Size.HALF) = WineFact(field.name, field.label(beverageType), value?.ifEmpty { null }, size = size)
            val type = fact(Field.BEVERAGE_TYPE, beverageType.label)
            val kind = fact(Field.SUBTYPE, subtype?.label(beverageType))
            val origin = listOf(fact(Field.PRODUCER, producer, WineFact.Size.WIDE), fact(Field.REGION, region), fact(Field.COUNTRY, country))
            val figures = listOfNotNull(
                fact(Field.VINTAGE, vintage, WineFact.Size.COMPACT), fact(Field.ALCOHOL, alcoholLabel, WineFact.Size.COMPACT),
                if (beverageType.showsPrice) fact(Field.PRICE, priceLabel, WineFact.Size.COMPACT) else null,
            )
            if (!isWine) return figures + type + kind + origin
            return figures + fact(Field.APPELLATION, appellation) + WineFact(WINDOW, L("Garde"), windowLabel) + origin + listOf(
                fact(Field.GRAPES, grapes, WineFact.Size.WIDE), type, fact(Field.COLOR, color.label), kind, fact(Field.CLASSIFICATION, classification),
                fact(Field.CUVEE, cuvee, WineFact.Size.WIDE),
            )
        }

    // What is saved

    fun submission(choice: ScanDestination, traits: LabelTraits?): ScanSubmission {
        fun filled(text: String) = text.trim().ifEmpty { null }
        fun ofWine(text: String) = if (isWine) filled(text) else null
        val note = filled(tastingNotes)
        val said = filled(recommendationComment)
        val hasTasting = isFavorite || rating > 0 || note != null || company.isNotEmpty()
        val tasting = if (!hasTasting) null else TastingEntry(tastingDate, rating.takeIf { it > 0 }, company.names.ifEmpty { null }, note, true.takeIf { isFavorite })
        val recommendation = if (recommender == null && said == null) null else RecommendationEntry(recommender?.name, said)
        return ScanSubmission(
            input = AddBeverageInput(
                name = name.trim(), beverageType = beverageType.graphQL.asOptional(), color = (if (isWine) color.graphQL else null).asOptional(),
                subtype = subtype?.graphQL.asOptional(), producer = filled(producer).asOptional(), vintage = vintage.toIntOrNull().asOptional(),
                appellation = ofWine(appellation).asOptional(), cuvee = ofWine(cuvee).asOptional(), region = filled(region).asOptional(), country = filled(country).asOptional(),
                grapeVarieties = grapes.split(",").map(String::trim).filter(String::isNotEmpty).takeIf { isWine }?.ifEmpty { null }.asOptional(),
                alcoholContent = Money.number(alcohol).asOptional(), classification = ofWine(classification).asOptional(),
                // Shown and typed in the person's currency; stored in euros.
                purchasePrice = Money.number(price)?.let(Money::toEur).asOptional(),
                drinkFrom = drinkFrom.toIntOrNull().takeIf { isWine }.asOptional(), drinkUntil = drinkUntil.toIntOrNull().takeIf { isWine }.asOptional(),
                giftedBy = giver?.name.asOptional(), latitude = location?.latitude.asOptional(), longitude = location?.longitude.asOptional(), placeName = location?.name.asOptional(),
                labelTraits = traits?.graphQLInput.asOptional(), tasting = tasting?.graphQL.asOptional(), recommendation = recommendation?.graphQL.asOptional(),
            ),
            choice = choice, bottles = bottles ?: 1, look = look(traits), details = placeDetails, isFavorite = isFavorite, isRecommended = recommendation != null,
            people = WineContactPhotos(giver, recommender).matching(giver?.name, recommender?.name), company = company,
        )
    }

    companion object {
        /** The tile holding both ends of the drinking window. */
        private const val WINDOW = "window"

        /** What a tile of the grid corrects. */
        fun fieldsOfFact(id: String): Set<Field> = if (id == WINDOW) setOf(Field.DRINK_FROM, Field.DRINK_UNTIL) else Field.entries.filter { it.name == id }.toSet()

        private fun alcoholText(value: Double) = "%.1f".format(Locale.ROOT, value)

        fun of(scan: ScanResult, location: TastingPlace? = null) = ScanReviewDraft(
            name = scan.name, beverageType = scan.beverageType, color = scan.color ?: WineColor.RED, subtype = scan.subtype, producer = scan.domain.orEmpty(),
            cuvee = scan.cuvee.orEmpty(), vintage = scan.vintage?.toString().orEmpty(), appellation = scan.appellation.orEmpty(), region = scan.region.orEmpty(),
            country = scan.country.orEmpty(), classification = scan.classification.orEmpty(), grapes = scan.grapeVarieties.joinToString(", "),
            alcohol = scan.alcoholContent?.let(::alcoholText).orEmpty(), price = scan.estimatedPrice?.let(Money::editableText).orEmpty(),
            drinkFrom = scan.drinkFrom?.toString().orEmpty(), drinkUntil = scan.drinkUntil?.toString().orEmpty(), isCase = scan.isCase,
            bottles = if (scan.isCase) scan.caseSize else 1, location = location,
        ).settled()
    }
}

/** The form as it is saved, and what was chosen for the bottle. */
data class ScanSubmission(
    val input: AddBeverageInput,
    val choice: ScanDestination,
    /** One, or those of a wine case. */
    val bottles: Int,
    /** How the placement draws each bottle, and the line under its name. */
    val look: WineDetail,
    val details: String,
    val isFavorite: Boolean,
    val isRecommended: Boolean,
    /** The portraits kept on this phone, never sent. */
    val people: WineContactPhotos,
    val company: List<TastingCompanion>,
)
