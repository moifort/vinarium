package com.polyforms.vinarium.features.wines

import com.polyforms.vinarium.features.cellar.CuveeSlot
import com.polyforms.vinarium.features.dashboard.DashboardWine
import com.polyforms.vinarium.features.dashboard.HistoryEvent
import com.polyforms.vinarium.graphql.fragment.WineDetailFields
import com.polyforms.vinarium.graphql.fragment.WineOpinionFields
import com.polyforms.vinarium.graphql.type.JournalEventType
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.Moment
import com.polyforms.vinarium.shared.MovementCellar
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelTraits
import com.polyforms.vinarium.shared.parseDate
import java.time.Instant
import kotlinx.serialization.Serializable

/** Everything the server says of one bottle (`UserWineDetail.swift`). */
@Serializable
data class WineDetail(
    val id: String,
    val name: String,
    val beverageType: BeverageType = BeverageType.WINE,
    val color: WineColor? = null,
    val subtype: BeverageSubtype? = null,
    val domain: String? = null,
    val vintage: Int? = null,
    val appellation: String? = null,
    val cuvee: String? = null,
    val region: String? = null,
    val country: String? = null,
    val grapeVarieties: List<String> = emptyList(),
    val alcoholContent: Double? = null,
    val classification: String? = null,
    val purchasePrice: Double? = null,
    val purchaseDate: Moment? = null,
    val drinkFrom: Int? = null,
    val drinkUntil: Int? = null,
    val notes: String? = null,
    val giftedBy: String? = null,
    val createdAt: Moment = Instant.EPOCH,
    val cellar: Place? = null,
    val consumption: Consumption? = null,
    val gift: Gift? = null,
    val recommendation: Recommendation? = null,
    val latitude: Double? = null,
    val longitude: Double? = null,
    val placeName: String? = null,
    /** False for a housemate's wine seen through the shared cellar: what only its owner may do is then hidden. */
    val isMine: Boolean = true,
    /** The owning household member's name, when the wine is not the viewer's own. */
    val ownerName: String? = null,
    /** The files hung on the sheet, oldest first. */
    val attachments: List<BeverageAttachment> = emptyList(),
    val labelFamily: LabelFamily? = null,
    val labelTraits: LabelTraits? = null,
    /** The bottle's moves in the cellar as the journal recorded them, most recent first. */
    val moves: List<Move> = emptyList(),
    /** What each person thinks of the bottle, oldest first. */
    val opinions: List<WineOpinion> = emptyList(),
    /** Every bottle of the same wine in the household's cellars, this one included. */
    val cuveeSlots: List<CuveeSlot> = emptyList(),
    /** Null while there is nothing to compare. */
    val priceTrend: PriceTrend? = null,
) {
    /** The bottle's place in a cellar. */
    @Serializable
    data class Place(
        val row: String,
        val col: Int,
        /** Null when only the row it was tapped on is known. */
        val dateIn: Moment? = null,
        val cellarID: String? = null,
        /** 0-based, to draw it on the cellar's plan. */
        val rowIndex: Int? = null,
        val colIndex: Int? = null,
        /** False in a cellar without slots. */
        val hasSlot: Boolean = true,
    ) {
        val position: String get() = "$row$col"

        /** The place of a bottle the journal has no line for; empty without a slot, the tile above already naming the cellar. */
        val recorded: BottlePlace get() = if (hasSlot) BottlePlace.Slot(position) else BottlePlace.Cellar("")
    }

    /** One line of the cellar journal for this bottle. A move between two slots is a removal and a placement on the same day. */
    @Serializable
    data class Move(
        val isPlacement: Boolean,
        val date: Moment,
        val place: BottlePlace,
        /** The housemate who moved it; null when the viewer did. */
        val byName: String? = null,
        val cellar: MovementCellar? = null,
    )

    @Serializable
    data class Gift(val date: Moment, val recipientName: String? = null)

    @Serializable
    data class Consumption(
        val date: Moment? = null,
        val rating: Int? = null,
        val tastingNotes: String? = null,
        val contacts: List<String> = emptyList(),
        val isFavorite: Boolean = false,
    )

    @Serializable
    data class Recommendation(val recommenderName: String? = null, val comment: String? = null)

    /** How the bottle came: bought, or received from someone. */
    data class Acquisition(val date: Instant, val giver: String?)

    val isInCellar: Boolean get() = cellar != null
    val place: TastingPlace? get() = if (latitude != null && longitude != null) TastingPlace(latitude, longitude, placeName) else null

    /** The price the page draws; the editor keeps the one on record. */
    val shownPrice: Double? get() = if (beverageType.showsPrice) purchasePrice else null

    /**
     * The addition timestamp dates an existing purchase or gift. A tasting or a recommendation alone
     * does not establish how the bottle was acquired.
     */
    val acquisition: Acquisition?
        get() {
            val giver = giftedBy?.trim()?.ifEmpty { null }
            if (giver == null && purchaseDate == null && purchasePrice == null) return null
            return Acquisition(purchaseDate ?: createdAt, giver)
        }

    companion object {
        fun of(w: WineDetailFields): WineDetail {
            val details = w.details?.onWineDetails
            return WineDetail(
                id = w.id, name = w.name, beverageType = BeverageType.of(w.beverageType), color = details?.color?.let(WineColor::of),
                subtype = w.subtype?.let(BeverageSubtype::of), domain = w.producer, vintage = details?.vintage, appellation = details?.appellation,
                cuvee = details?.cuvee, region = w.region, country = w.country, grapeVarieties = details?.grapeVarieties.orEmpty(),
                alcoholContent = w.alcoholContent, classification = details?.classification, purchasePrice = w.purchase?.price,
                purchaseDate = parseDate(w.purchase?.date), drinkFrom = details?.drinkWindow?.from, drinkUntil = details?.drinkWindow?.until,
                notes = w.notes, giftedBy = w.gift?.received?.from, createdAt = parseDate(w.createdAt) ?: Instant.now(),
                cellar = w.cellar?.let { Place(it.rowLabel, it.colLabel, parseDate(it.createdAt), it.cellarId, it.row, it.col, it.hasSlot) },
                consumption = w.consumption?.let { Consumption(parseDate(it.consumedDate), it.rating, it.tastingNotes, it.contacts.orEmpty(), it.favorite ?: false) },
                gift = w.gift?.given?.let { Gift(parseDate(it.date) ?: Instant.now(), it.recipientName) },
                recommendation = w.recommendation?.let { Recommendation(it.recommenderName, it.comment) },
                latitude = w.place?.latitude, longitude = w.place?.longitude, placeName = w.place?.name, isMine = w.isMine, ownerName = w.ownerName,
                attachments = w.attachments.map { BeverageAttachment.of(it.beverageAttachmentFields) },
                labelFamily = LabelFamily.of(w.labelFamily.rawValue), labelTraits = LabelTraits.of(w.labelTraits?.labelTraitsFields),
                moves = w.history.mapNotNull { event ->
                    Move(
                        event.type != JournalEventType.OUT, parseDate(event.date) ?: return@mapNotNull null, BottlePlace.journal(event.position, event.hasSlot, event.cellarName),
                        if (event.actor.isMine) null else event.actor.displayName, MovementCellar.of(event.cellarId, event.cellarName),
                    )
                },
                opinions = w.opinions.map { WineOpinion.of(it.wineOpinionFields) },
                cuveeSlots = w.cuveeSlots.map { CuveeSlot(it.beverageId, it.cellarId, it.row, it.col, it.rowLabel, it.colLabel, it.hasSlot) },
                priceTrend = w.priceTrend?.let { trend -> PriceTrend.of(trend.points.mapNotNull { point -> parseDate(point.at)?.let { PriceTrend.Point(point.price, it) } }) },
            )
        }
    }
}

/**
 * What the screen a wine was tapped on already knows of it, enough to draw the page while its own
 * request is on its way.
 */
class WinePreview(
    val wine: WineDetail,
    /** False when only the hero is known: the page then waits under it. */
    val hasFacts: Boolean,
) {
    companion object {
        /** A row of the wine list or of the search. */
        fun of(w: Wine) = WinePreview(
            WineDetail(
                id = w.id, name = w.name, beverageType = w.beverageType, color = w.color, subtype = w.subtype, domain = w.domain, vintage = w.vintage,
                appellation = w.appellation, region = w.region, country = w.country, grapeVarieties = w.grapeVarieties.orEmpty(), alcoholContent = w.alcoholContent,
                classification = w.classification, purchasePrice = w.purchasePrice, purchaseDate = parseDate(w.purchaseDate), drinkFrom = w.drinkFrom,
                drinkUntil = w.drinkUntil, notes = w.notes, giftedBy = w.giftedBy,
                cellar = if (!w.isInCellar) null
                else WineDetail.Place(w.cellarRowLabel.orEmpty(), w.cellarColLabel ?: 0, null, w.cellarId, w.cellarRow, w.cellarCol, w.cellarHasSlot ?: true),
                consumption = WineDetail.Consumption(w.consumedDate, w.rating, null, w.contacts.orEmpty(), w.isFavorite),
                recommendation = if (w.recommendedBy == null && w.recommendationComment == null) null else WineDetail.Recommendation(w.recommendedBy, w.recommendationComment),
                latitude = w.latitude, longitude = w.longitude, placeName = w.placeName, isMine = w.ownerName == null, ownerName = w.ownerName,
                labelFamily = w.labelFamily, labelTraits = w.labelTraits,
            ),
            hasFacts = true,
        )

        /** A card of the home: its slot too, as long as a bottle stands in it. */
        fun of(w: DashboardWine) = WinePreview(
            WineDetail(
                id = w.id, name = w.name, beverageType = w.beverageType, color = w.color, subtype = w.subtype, domain = w.producer, vintage = w.vintage,
                appellation = w.appellation, region = w.region, country = w.country, classification = w.classification, purchasePrice = w.estimatedPrice,
                drinkUntil = w.drinkUntil,
                cellar = if (w.position == null || (w.stock ?: 0) == 0) null
                else WineDetail.Place(w.position.take(1), (w.slot?.second ?: -1) + 1, null, w.cellarID, w.slot?.first, w.slot?.second, w.hasSlot),
                consumption = WineDetail.Consumption(w.tastingDate, w.rating, null, emptyList(), w.isFavorite),
                labelFamily = w.labelFamily, labelTraits = w.labelTraits,
            ),
            hasFacts = true,
        )

        /** A movement of the journal: the bottle, not where it came from. */
        fun of(event: HistoryEvent) = WinePreview(
            WineDetail(
                id = event.wineID, name = event.name, beverageType = event.beverageType, color = event.color, subtype = event.subtype, domain = event.producer, vintage = event.vintage,
                labelFamily = event.labelFamily, labelTraits = event.labelTraits,
            ),
            hasFacts = false,
        )

        /** A wine of the wines tab's first page. */
        fun of(b: WinesShowcase.Bottle) = WinePreview(
            WineDetail(
                id = b.id, name = b.name, beverageType = b.beverageType, color = b.color, subtype = b.subtype, domain = b.producer, vintage = b.vintage,
                appellation = b.appellation, region = b.region, country = b.country, labelFamily = b.labelFamily, labelTraits = b.labelTraits,
            ),
            hasFacts = false,
        )
    }
}

/** What one person thinks of a bottle. One per person; only the viewer's own is rewritten from the sheet. */
@Serializable
data class WineOpinion(
    val isMine: Boolean,
    /** Who said it, when it is not the viewer. */
    val authorName: String? = null,
    val comment: String? = null,
    val rating: Int? = null,
    val isFavorite: Boolean = false,
    /** Null when unknown. */
    val saidAt: Moment? = null,
) {
    companion object {
        fun of(o: WineOpinionFields) = WineOpinion(o.isMine, o.authorName, o.comment, o.rating, o.favorite, parseDate(o.saidAt))
    }
}
