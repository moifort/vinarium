package com.polyforms.vinarium.features.wines

import com.apollographql.apollo.api.Optional
import com.polyforms.vinarium.graphql.type.RecommendationInput
import com.polyforms.vinarium.graphql.type.TastingInput
import com.polyforms.vinarium.graphql.type.UpdateBeverageInput
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.asOptional
import com.polyforms.vinarium.shared.iso
import java.time.Instant
import kotlinx.serialization.Serializable

/**
 * A tasting note as sent to the server, which overlays the fields it receives onto the existing note:
 * an absent field leaves the previous value in place. An empty comment is sent as it is, that is how
 * the person erases what they wrote; a rating of zero is sent as an explicit null.
 */
data class TastingEntry(
    val consumedDate: Instant? = null,
    val rating: Int? = null,
    val contacts: List<String>? = null,
    val tastingNotes: String? = null,
    val isFavorite: Boolean? = null,
) {
    val graphQL: TastingInput
        get() = TastingInput(
            consumedDate = consumedDate?.iso.asOptional(),
            contacts = contacts.asOptional(),
            favorite = isFavorite.asOptional(),
            rating = if (rating == 0) Optional.Present(null) else rating.asOptional(),
            tastingNotes = Optional.presentIfNotNull(tastingNotes),
        )
}

/** Who recommended a wine, and what they said. */
data class RecommendationEntry(val recommenderName: String? = null, val comment: String? = null) {
    val graphQL: RecommendationInput get() = RecommendationInput(comment.asOptional(), recommenderName.asOptional())
}

/** What the bottle's own record becomes. Null leaves a field alone; a field listed in [cleared] is taken away. */
data class WineChange(
    val name: String? = null,
    val beverageType: BeverageType? = null,
    val color: WineColor? = null,
    val subtype: BeverageSubtype? = null,
    val producer: String? = null,
    val vintage: Int? = null,
    val appellation: String? = null,
    val cuvee: String? = null,
    val region: String? = null,
    val country: String? = null,
    val grapeVarieties: List<String>? = null,
    val classification: String? = null,
    val alcoholContent: Double? = null,
    val purchasePrice: Double? = null,
    val purchaseDate: Instant? = null,
    val drinkFrom: Int? = null,
    val drinkUntil: Int? = null,
    val giftedBy: String? = null,
    val notes: String? = null,
    val place: TastingPlace? = null,
    val cleared: Set<Field> = emptySet(),
) {
    enum class Field {
        PRODUCER, VINTAGE, APPELLATION, CUVEE, REGION, COUNTRY, GRAPES, CLASSIFICATION, ALCOHOL, PRICE, PURCHASE_DATE, DRINK_FROM,
        DRINK_UNTIL, GIFTED_BY, NOTES, PLACE, SUBTYPE,
    }

    val graphQL: UpdateBeverageInput
        get() {
            fun <T : Any> field(field: Field, value: T?): Optional<T?> = if (field in cleared) Optional.Present(null) else value.asOptional()
            return UpdateBeverageInput(
                alcoholContent = field(Field.ALCOHOL, alcoholContent),
                appellation = field(Field.APPELLATION, appellation),
                beverageType = beverageType?.graphQL.asOptional(),
                classification = field(Field.CLASSIFICATION, classification),
                color = color?.graphQL.asOptional(),
                country = field(Field.COUNTRY, country),
                cuvee = field(Field.CUVEE, cuvee),
                drinkFrom = field(Field.DRINK_FROM, drinkFrom),
                drinkUntil = field(Field.DRINK_UNTIL, drinkUntil),
                giftedBy = field(Field.GIFTED_BY, giftedBy),
                grapeVarieties = field(Field.GRAPES, grapeVarieties),
                latitude = field(Field.PLACE, place?.latitude),
                longitude = field(Field.PLACE, place?.longitude),
                name = name.asOptional(),
                notes = field(Field.NOTES, notes),
                placeName = field(Field.PLACE, place?.name),
                producer = field(Field.PRODUCER, producer),
                purchaseDate = field(Field.PURCHASE_DATE, purchaseDate?.iso),
                purchasePrice = field(Field.PRICE, purchasePrice),
                region = field(Field.REGION, region),
                subtype = field(Field.SUBTYPE, subtype?.graphQL),
                vintage = field(Field.VINTAGE, vintage),
            )
        }
}

/** Where a bottle was tasted. */
@Serializable
data class TastingPlace(val latitude: Double, val longitude: Double, val name: String? = null)

/** The bottle given away, as its record is corrected. */
data class GiftDraft(val recipientName: String = "", val date: Instant = Instant.now())

/** A rating of 0 means the wine was never scored. */
data class TastingDraft(val rating: Int = 0, val consumedDate: Instant? = null, val contacts: List<TastingCompanion> = emptyList(), val tastingNotes: String = "")

data class RecommendationDraft(val recommenderName: String = "", val comment: String = "")

/** What the edit form opens on, as it is typed. */
data class WineEditFields(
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
    val grapeVarieties: String = "",
    val purchasePrice: String = "",
    val purchaseDate: Instant? = null,
    /** Used only when the person explicitly adds a date. */
    val suggestedPurchaseDate: Instant = Instant.now(),
    val drinkFrom: String = "",
    val drinkUntil: String = "",
    val giftedBy: String = "",
    val notes: String = "",
    val alcoholContent: String = "",
    val place: TastingPlace? = null,
    /** Only for a bottle already given away: the form corrects that record, it never creates one. */
    val gift: GiftDraft? = null,
    val tasting: TastingDraft = TastingDraft(),
    val recommendation: RecommendationDraft = RecommendationDraft(),
) {
    /** The bottle's own record as typed, with every field the person left empty listed for erasure. */
    fun change(initial: WineEditFields): WineChange {
        val isWine = beverageType == BeverageType.WINE
        val varieties = grapeVarieties.split(",").map(String::trim).filter(String::isNotEmpty)
        fun text(value: String) = value.ifEmpty { null }
        fun ofWine(value: String) = if (isWine) value.ifEmpty { null } else null
        val cleared = buildSet {
            fun empty(field: WineChange.Field, isEmpty: Boolean) { if (isEmpty) add(field) }
            empty(WineChange.Field.PRODUCER, producer.isEmpty())
            empty(WineChange.Field.REGION, region.isEmpty())
            empty(WineChange.Field.COUNTRY, country.isEmpty())
            empty(WineChange.Field.NOTES, notes.isEmpty())
            empty(WineChange.Field.GIFTED_BY, giftedBy.isEmpty() && initial.giftedBy.isNotEmpty())
            empty(WineChange.Field.ALCOHOL, alcoholContent.isEmpty())
            empty(WineChange.Field.PRICE, purchasePrice.isEmpty())
            empty(WineChange.Field.PURCHASE_DATE, purchaseDate == null)
            empty(WineChange.Field.VINTAGE, vintage.isEmpty())
            empty(WineChange.Field.SUBTYPE, subtype == null)
            empty(WineChange.Field.PLACE, place == null)
            // The wine-only fields keep their stored value on a drink that is no longer a wine: an
            // erasure worked out from a form that hides the field would be a guess.
            if (isWine) {
                empty(WineChange.Field.APPELLATION, appellation.isEmpty())
                empty(WineChange.Field.CUVEE, cuvee.isEmpty())
                empty(WineChange.Field.CLASSIFICATION, classification.isEmpty())
                empty(WineChange.Field.GRAPES, varieties.isEmpty())
                empty(WineChange.Field.DRINK_FROM, drinkFrom.isEmpty())
                empty(WineChange.Field.DRINK_UNTIL, drinkUntil.isEmpty())
            }
        }
        return WineChange(
            name = name, beverageType = beverageType, color = color.takeIf { isWine }, subtype = subtype, producer = text(producer),
            vintage = vintage.trim().toIntOrNull(), appellation = ofWine(appellation), cuvee = ofWine(cuvee), region = text(region), country = text(country),
            grapeVarieties = varieties.takeIf { isWine && it.isNotEmpty() }, classification = ofWine(classification),
            alcoholContent = Money.number(alcoholContent),
            // The field is shown and typed in the person's currency; the server stores euros.
            purchasePrice = Money.number(purchasePrice)?.let(Money::toEur), purchaseDate = purchaseDate,
            drinkFrom = drinkFrom.trim().toIntOrNull(), drinkUntil = drinkUntil.trim().toIntOrNull(), giftedBy = text(giftedBy), notes = text(notes),
            place = place, cleared = cleared,
        )
    }

    companion object {
        fun of(detail: WineDetail, photos: Map<String, Thumbnail>) = WineEditFields(
            name = detail.name, beverageType = detail.beverageType, color = detail.color ?: WineColor.RED, subtype = detail.subtype,
            producer = detail.domain.orEmpty(), cuvee = detail.cuvee.orEmpty(), vintage = detail.vintage?.toString().orEmpty(),
            appellation = detail.appellation.orEmpty(), region = detail.region.orEmpty(), country = detail.country.orEmpty(),
            classification = detail.classification.orEmpty(), grapeVarieties = detail.grapeVarieties.joinToString(", "),
            purchasePrice = detail.purchasePrice?.let(Money::editableText).orEmpty(), purchaseDate = detail.purchaseDate,
            suggestedPurchaseDate = detail.createdAt, drinkFrom = detail.drinkFrom?.toString().orEmpty(), drinkUntil = detail.drinkUntil?.toString().orEmpty(),
            giftedBy = detail.giftedBy.orEmpty(), notes = detail.notes.orEmpty(), alcoholContent = detail.alcoholContent?.let(Money::decimalText).orEmpty(),
            place = detail.place, gift = detail.gift?.let { GiftDraft(it.recipientName.orEmpty(), it.date) },
            tasting = TastingDraft(
                detail.consumption?.rating ?: 0, detail.consumption?.date,
                detail.consumption?.contacts.orEmpty().map { TastingCompanion(it, photos[it]) }, detail.consumption?.tastingNotes.orEmpty(),
            ),
            recommendation = RecommendationDraft(detail.recommendation?.recommenderName.orEmpty(), detail.recommendation?.comment.orEmpty()),
        )
    }
}

/** What the form hands back: the whole sheet as typed, and the portraits of the people it names. */
data class WineEditSubmission(val fields: WineEditFields, val change: WineChange, val peoplePhotos: WineContactPhotos)
