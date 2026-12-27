package com.polyforms.vinarium.features.scan

import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.graphql.EnrichBeverageQuery
import com.polyforms.vinarium.graphql.fragment.AddedBeverageFields
import com.polyforms.vinarium.graphql.fragment.ScanResultFields
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.LabelTraits

/** What a label, or a few words, were read as (`ScanResult.swift`). */
data class ScanResult(
    /** False when the picture held no label that can be identified: the "no result" page rather than an empty form. */
    val recognized: Boolean = true,
    val name: String,
    val beverageType: BeverageType = BeverageType.WINE,
    val domain: String? = null,
    val vintage: Int? = null,
    val appellation: String? = null,
    val cuvee: String? = null,
    val region: String? = null,
    val country: String? = null,
    val color: WineColor? = null,
    val subtype: BeverageSubtype? = null,
    val grapeVarieties: List<String> = emptyList(),
    val alcoholContent: Double? = null,
    val classification: String? = null,
    val drinkFrom: Int? = null,
    val drinkUntil: Int? = null,
    val estimatedPrice: Double? = null,
    /** What the photographed label looks like; null for words. */
    val labelTraits: LabelTraits? = null,
    /** A wine case, closed or open, rather than a bottle. */
    val isCase: Boolean = false,
    /** The bottles the case holds; null when nothing on it says so. */
    val caseSize: Int? = null,
) {
    /** The web search has nothing left to bring. */
    val hasMarketFields: Boolean
        get() = estimatedPrice != null && (beverageType != BeverageType.WINE || drinkFrom != null && drinkUntil != null && grapeVarieties.isNotEmpty())

    companion object {
        /** The server's answer, the same shape for a photo and for words. */
        fun of(s: ScanResultFields) = ScanResult(
            recognized = s.recognized, name = s.name, beverageType = BeverageType.of(s.beverageType), domain = s.domain, vintage = s.vintage,
            appellation = s.appellation, cuvee = s.cuvee, region = s.region, country = s.country, color = s.color?.let(WineColor::of),
            subtype = s.subtype?.let(BeverageSubtype::of), grapeVarieties = s.grapeVarieties.orEmpty(), alcoholContent = s.alcoholContent,
            classification = s.classification, drinkFrom = s.drinkFrom, drinkUntil = s.drinkUntil, estimatedPrice = s.estimatedPrice,
            labelTraits = LabelTraits.of(s.labelTraits?.labelTraitsFields), isCase = s.isCase, caseSize = s.caseSize,
        )
    }
}

/** What the web search finds of a drink, after the photo was read. */
data class BeverageEnrichment(
    val subtype: BeverageSubtype? = null,
    val domain: String? = null,
    val cuvee: String? = null,
    val alcoholContent: Double? = null,
    val estimatedPrice: Double? = null,
    val drinkFrom: Int? = null,
    val drinkUntil: Int? = null,
    val grapeVarieties: List<String> = emptyList(),
    val region: String? = null,
    val country: String? = null,
    val classification: String? = null,
    val appellation: String? = null,
) {
    companion object {
        fun of(e: EnrichBeverageQuery.EnrichBeverage) = BeverageEnrichment(
            e.subtype?.let(BeverageSubtype::of), e.domain, e.cuvee, e.alcoholContent, e.estimatedPrice, e.drinkFrom, e.drinkUntil,
            e.grapeVarieties.orEmpty(), e.region, e.country, e.classification, e.appellation,
        )
    }
}

/** The cellar a scan was opened from: its bottles go there without asking which cellar. */
data class ScanCellar(
    val cellar: CellarSummary,
    /** Opened by the empty cellar's own button: the bottle can only be meant for it, so "just save" is not offered. */
    val isMeantForIt: Boolean = false,
)

/** What to do with the bottle once it is checked. */
enum class ScanDestination(private val key: String, val symbol: String) {
    CELLAR("Ranger en cave", "square.grid.3x3"), JUST_SAVE("Juste enregistrer", "checkmark.circle");

    /** Names the cellar the scan was opened from, unless nobody named it. */
    fun label(cellar: CellarSummary?): String = cellar?.name?.takeIf { this == CELLAR }?.let { L("Ranger dans %@", it) } ?: L(key)
}

/** One bottle written by an add. */
data class AddedBottle(val id: String, val name: String, val beverageType: BeverageType = BeverageType.WINE, val color: WineColor? = null, val vintage: Int? = null) {
    companion object {
        fun of(fields: AddedBeverageFields) = AddedBottle(
            fields.id, fields.name, BeverageType.of(fields.beverageType), fields.details?.onWineDetails?.color?.let(WineColor::of), fields.details?.onWineDetails?.vintage,
        )
    }
}
