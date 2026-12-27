package com.polyforms.vinarium.shared

import androidx.compose.foundation.layout.size
import com.polyforms.vinarium.graphql.fragment.WineListFields
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelTraits
import java.time.Instant
import kotlinx.serialization.Serializable

/** A drink as every list shows it; its sheet reads the rest. */
@Serializable
data class Wine(
    val id: String,
    val name: String,
    val beverageType: BeverageType = BeverageType.WINE,
    val color: WineColor? = null,
    val subtype: BeverageSubtype? = null,
    val domain: String? = null,
    val vintage: Int? = null,
    val appellation: String? = null,
    val region: String? = null,
    val country: String? = null,
    val grapeVarieties: List<String>? = null,
    val alcoholContent: Double? = null,
    val classification: String? = null,
    val purchasePrice: Double? = null,
    val purchaseDate: String? = null,
    val drinkFrom: Int? = null,
    val drinkUntil: Int? = null,
    val notes: String? = null,
    val giftedBy: String? = null,
    val rating: Int? = null,
    val isFavorite: Boolean = false,
    val giftedTo: String? = null,
    val recommendedBy: String? = null,
    val contacts: List<String>? = null,
    val latitude: Double? = null,
    val longitude: Double? = null,
    val placeName: String? = null,
    val isInCellar: Boolean = false,
    /** The slot the list already knows, so a row's sheet shows its cellar before its own request lands. */
    val cellarRowLabel: String? = null,
    val cellarColLabel: Int? = null,
    val cellarRow: Int? = null,
    val cellarCol: Int? = null,
    val cellarId: String? = null,
    /** False in a cellar without slots. */
    val cellarHasSlot: Boolean? = null,
    val recommendationComment: String? = null,
    val consumedDate: Moment? = null,
    val isGifted: Boolean = false,
    val isRecommended: Boolean = false,
    /** The household member this wine belongs to; null when it is the reader's own. */
    val ownerName: String? = null,
    val labelFamily: LabelFamily? = null,
    /** The real label as the scan read it, absent for a wine never scanned. */
    val labelTraits: LabelTraits? = null,
    val createdAt: Moment = Instant.EPOCH,
    val updatedAt: Moment = Instant.EPOCH,
) {
    val bottleStyle: BottleStyle
        get() = BottleStyle.of(id, beverageType, subtype, color, labelFamily, labelTraits, vintage)

    /** The producer above the name in the lists; null when the name already carries it. */
    val listDomain: String? get() = overline(domain, name)

    /** A row's subtitle: vintage, region, price, then the related person. */
    val listSubtitle: String?
        get() = listOfNotNull(
            vintage?.toString(), region, purchasePrice?.let { Money.formatted(it, 0) },
            giftedBy?.let { L("Offert par %@", abbreviated(it)) },
            giftedTo?.let { L("Offert à %@", abbreviated(it)) },
            recommendedBy?.let { L("Conseillé par %@", abbreviated(it)) },
        ).ifEmpty { null }?.joinToString(" • ")

    companion object {
        /** The one mapping of the lists and the search. */
        fun of(w: WineListFields): Wine {
            val details = w.details?.onWineDetails
            val type = BeverageType.of(w.beverageType)
            return Wine(
                id = w.id,
                name = w.name,
                beverageType = type,
                color = details?.color?.let(WineColor::of),
                subtype = w.subtype?.let(BeverageSubtype::of),
                domain = w.producer,
                vintage = details?.vintage,
                appellation = details?.appellation,
                region = w.region,
                country = w.country,
                grapeVarieties = details?.grapeVarieties,
                alcoholContent = w.alcoholContent,
                classification = details?.classification,
                purchasePrice = if (type.showsPrice) w.purchase?.price else null,
                purchaseDate = w.purchase?.date,
                drinkFrom = details?.drinkWindow?.from,
                drinkUntil = details?.drinkWindow?.until,
                notes = w.notes,
                giftedBy = w.gift?.received?.from,
                rating = w.consumption?.rating,
                isFavorite = w.consumption?.favorite ?: false,
                giftedTo = w.gift?.given?.recipientName,
                recommendedBy = w.recommendation?.recommenderName,
                contacts = w.consumption?.contacts,
                latitude = w.place?.latitude,
                longitude = w.place?.longitude,
                placeName = w.place?.name,
                isInCellar = w.cellar != null,
                cellarRowLabel = w.cellar?.rowLabel,
                cellarColLabel = w.cellar?.colLabel,
                cellarRow = w.cellar?.row,
                cellarCol = w.cellar?.col,
                cellarId = w.cellar?.cellarId,
                cellarHasSlot = w.cellar?.hasSlot,
                recommendationComment = w.recommendation?.comment,
                consumedDate = parseDate(w.consumption?.consumedDate),
                // The gifted view means gifts received, not a wine handed to someone else.
                isGifted = w.gift?.received != null,
                isRecommended = w.recommendation != null,
                ownerName = w.ownerName,
                labelFamily = LabelFamily.of(w.labelFamily.rawValue),
                labelTraits = LabelTraits.of(w.labelTraits?.labelTraitsFields),
                createdAt = parseDate(w.createdAt) ?: Instant.now(),
                updatedAt = parseDate(w.updatedAt) ?: Instant.now(),
            )
        }

        /** "Marie Dupont" becomes "Marie D.". */
        fun abbreviated(fullName: String): String {
            val parts = fullName.split(" ").filter(String::isNotEmpty)
            return if (parts.size >= 2) "${parts.first()} ${parts.last().first()}." else fullName
        }

        /** The producer to set above `name`, null when the name already carries it, case and accents aside. */
        fun overline(producer: String?, name: String): String? =
            producer?.trim()?.ifEmpty { null }?.takeUnless { name.containsFolded(it) }

        /**
         * The domain written under a wine's name: kept when the name only contains it, null only when
         * the name is the domain itself.
         */
        fun domain(producer: String?, name: String): String? =
            producer?.trim()?.ifEmpty { null }?.takeUnless { folded(it) == folded(name) }
    }
}
