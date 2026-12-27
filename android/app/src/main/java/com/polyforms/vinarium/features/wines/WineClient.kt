package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.lazy.items
import androidx.compose.ui.layout.layout
import com.apollographql.apollo.api.Optional
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.graphql.ConsumeBottleMutation
import com.polyforms.vinarium.graphql.DeleteWineMutation
import com.polyforms.vinarium.graphql.GiftBottleMutation
import com.polyforms.vinarium.graphql.PeopleQuery
import com.polyforms.vinarium.graphql.SaveWineSheetMutation
import com.polyforms.vinarium.graphql.SetWineCommentMutation
import com.polyforms.vinarium.graphql.WineDetailQuery
import com.polyforms.vinarium.graphql.WineListQuery
import com.polyforms.vinarium.graphql.type.BeverageListMode
import com.polyforms.vinarium.graphql.type.BeverageSheetInput
import com.polyforms.vinarium.graphql.type.BeverageSort
import com.polyforms.vinarium.graphql.type.BeverageStatusFilter
import com.polyforms.vinarium.graphql.type.CellarLayout
import com.polyforms.vinarium.graphql.type.ConsumptionInput
import com.polyforms.vinarium.graphql.type.GiftInput
import com.polyforms.vinarium.graphql.type.GivenGiftInput
import com.polyforms.vinarium.graphql.type.SortOrder
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.asOptional
import com.polyforms.vinarium.shared.iso

/** One page of the wine list, mirroring the server's `Wines` payload. */
data class WinePage(val items: List<Wine>, val hasMore: Boolean)

interface WineClient {
    suspend fun list(filters: WineListFilters, limit: Int, after: String?): WinePage

    /** The sheet in one request: the wine, and the household's cellars that name its slot and draw its grid. */
    suspend fun detail(id: String): Pair<WineDetail, List<CellarSummary>>

    /**
     * Saves the whole sheet in one call, only the parts the person touched: an absent part is left
     * alone. Returns the sheet as saved, so the screen needs no second read.
     */
    suspend fun save(id: String, change: WineChange? = null, tasting: TastingEntry? = null, gift: GiftDraft? = null, recommendation: RecommendationEntry? = null): WineDetail

    /** Writes the viewer's comment on a bottle, replacing theirs; null erases it. */
    suspend fun comment(id: String, text: String?): WineDetail
    suspend fun delete(id: String)

    /** Takes the bottle out of its cellar, drunk. */
    suspend fun consume(id: String, tasting: TastingEntry)

    /** Takes the bottle out of its cellar, given away. */
    suspend fun give(id: String, gift: GiftDraft)

    /** The people already named on the account's own bottles. */
    suspend fun people(): List<KnownPerson>

    companion object {
        val live = object : WineClient {
            override suspend fun list(filters: WineListFilters, limit: Int, after: String?): WinePage {
                val page = GraphQLClient.fetch(
                    WineListQuery(
                        mode = Optional.Present(BeverageListMode.safeValueOf(filters.mode.name)),
                        status = Optional.Present(BeverageStatusFilter.safeValueOf(filters.status.name)),
                        color = filters.color?.graphQL.asOptional(),
                        beverageType = filters.type?.graphQL.asOptional(),
                        // By person, the sections are worked out here: the server returns that whole view.
                        sort = Optional.Present(if (filters.sort == WineSort.PERSON) BeverageSort.UPDATED_AT else BeverageSort.safeValueOf(filters.sort.name)),
                        order = Optional.Present(if (filters.descending) SortOrder.DESC else SortOrder.ASC),
                        limit = Optional.Present(limit),
                        after = after.asOptional(),
                    ),
                ).beverages
                return WinePage(page.items.map { Wine.of(it.wineListFields) }, page.hasMore)
            }

            override suspend fun detail(id: String): Pair<WineDetail, List<CellarSummary>> {
                val data = GraphQLClient.fetch(WineDetailQuery(id))
                val wine = data.beverage ?: throw ApiError.InvalidResponse()
                return WineDetail.of(wine.wineDetailFields) to
                    data.cellars.map { CellarSummary(it.id, it.name, it.isPrimary, it.layout == CellarLayout.OPEN, it.rows, it.cols) }
            }

            override suspend fun save(id: String, change: WineChange?, tasting: TastingEntry?, gift: GiftDraft?, recommendation: RecommendationEntry?): WineDetail {
                val input = BeverageSheetInput(
                    beverage = change?.graphQL.asOptional(),
                    gift = gift?.let { GivenGiftInput(Optional.Present(it.date.iso), it.recipientName.ifEmpty { null }.asOptional()) }.asOptional(),
                    recommendation = recommendation?.graphQL.asOptional(),
                    tasting = tasting?.graphQL.asOptional(),
                )
                return WineDetail.of(GraphQLClient.perform(SaveWineSheetMutation(id, input)).saveBeverageSheet.wineDetailFields)
            }

            override suspend fun comment(id: String, text: String?): WineDetail =
                WineDetail.of(GraphQLClient.perform(SetWineCommentMutation(id, text.asOptional())).setComment.wineDetailFields)

            override suspend fun delete(id: String) {
                GraphQLClient.perform(DeleteWineMutation(id))
            }

            override suspend fun consume(id: String, tasting: TastingEntry) {
                val input = ConsumptionInput(
                    consumedDate = tasting.consumedDate?.iso.asOptional(), contacts = tasting.contacts.asOptional(),
                    rating = tasting.rating.asOptional(), tastingNotes = tasting.tastingNotes.asOptional(),
                )
                GraphQLClient.perform(ConsumeBottleMutation(id, input))
            }

            override suspend fun give(id: String, gift: GiftDraft) {
                GraphQLClient.perform(GiftBottleMutation(id, GiftInput(gift.date.iso, gift.recipientName.ifEmpty { null }.asOptional())))
            }

            override suspend fun people(): List<KnownPerson> =
                GraphQLClient.fetch(PeopleQuery()).people.map { KnownPerson(it.name, it.gave, it.received, it.recommended, it.tasted) }
        }
    }
}
