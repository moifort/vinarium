package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.lazy.items
import com.apollographql.apollo.api.Optional
import com.polyforms.vinarium.graphql.WineListQuery
import com.polyforms.vinarium.graphql.type.BeverageListMode
import com.polyforms.vinarium.graphql.type.BeverageSort
import com.polyforms.vinarium.graphql.type.BeverageStatusFilter
import com.polyforms.vinarium.graphql.type.SortOrder
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.asOptional

/** One page of the wine list, mirroring the server's `Wines` payload. */
data class WinePage(val items: List<Wine>, val hasMore: Boolean)

interface WineClient {
    suspend fun list(filters: WineListFilters, limit: Int, after: String?): WinePage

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
        }
    }
}
