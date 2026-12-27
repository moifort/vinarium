package com.polyforms.vinarium.features.search

import com.apollographql.apollo.api.Optional
import com.polyforms.vinarium.features.wines.WineGroup
import com.polyforms.vinarium.features.wines.WineStatusFilter
import com.polyforms.vinarium.graphql.SearchQuery
import com.polyforms.vinarium.graphql.type.BeverageStatusFilter
import com.polyforms.vinarium.graphql.type.SearchFiltersInput
import com.polyforms.vinarium.graphql.type.SearchMatchedField
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.asOptional

/** A wine that matched the search, and whether it only did through a person. */
data class SearchHit(val wine: Wine, val matched: List<SearchMatchedField>) {
    /**
     * A wine matched on one of its own attributes lands in the section of its status; a wine matched
     * only through a person lands in that relationship's.
     */
    val section: SearchSection
        get() {
            if (matched.isNotEmpty() && matched.all { it in people }) return when {
                SearchMatchedField.GIFTED_BY in matched || SearchMatchedField.GIFT_RECIPIENT in matched -> SearchSection.GIFTED
                SearchMatchedField.RECOMMENDER in matched -> SearchSection.RECOMMENDED
                else -> SearchSection.TASTED_WITH
            }
            return if (wine.isInCellar) SearchSection.IN_CELLAR else if (wine.consumedDate != null) SearchSection.CONSUMED else SearchSection.OTHER
        }

    private companion object {
        val people = setOf(SearchMatchedField.GIFTED_BY, SearchMatchedField.GIFT_RECIPIENT, SearchMatchedField.RECOMMENDER, SearchMatchedField.TASTING_CONTACT)
    }
}

/** One section per kind of result, in the order they are shown. */
enum class SearchSection(private val key: String) {
    IN_CELLAR("En cave"), CONSUMED("Déjà bus"), OTHER("Autres vins"), GIFTED("Cadeaux"), RECOMMENDED("Conseillés"), TASTED_WITH("Dégustés avec");

    val label: String get() = L(key)
}

/** `total` counts the wines that matched before the server's limit. */
data class SearchResults(val hits: List<SearchHit> = emptyList(), val total: Int = 0) {
    /** The server's relevance order is kept inside each section. */
    val groups: List<WineGroup> get() = hits.groupBy { it.section }.toSortedMap().map { (section, hits) -> WineGroup(section.label, hits.map { it.wine }) }
}

/** The filters sent alongside the text; they add up. */
data class SearchFilters(
    val colors: Set<WineColor> = emptySet(),
    val types: Set<BeverageType> = emptySet(),
    val isFavorite: Boolean = false,
    val status: WineStatusFilter = WineStatusFilter.ALL,
    val isGifted: Boolean = false,
) {
    val isActive: Boolean get() = this != SearchFilters()

    /** Only the active ones are sent, so the server leaves the others alone. */
    val graphQL: SearchFiltersInput
        get() = SearchFiltersInput(
            beverageTypes = types.map { it.graphQL }.ifEmpty { null }.asOptional(), colors = colors.map { it.graphQL }.ifEmpty { null }.asOptional(),
            favorite = true.takeIf { isFavorite }.asOptional(), gifted = true.takeIf { isGifted }.asOptional(),
            status = when (status) {
                WineStatusFilter.ALL -> null
                WineStatusFilter.IN_CELLAR -> BeverageStatusFilter.IN_CELLAR
                WineStatusFilter.CONSUMED -> BeverageStatusFilter.CONSUMED
            }.asOptional(),
        )
}

fun interface SearchClient {
    suspend fun search(query: String, filters: SearchFilters): SearchResults

    companion object {
        /** The number of hits is left to the server, so it can be retuned without an update of the app. */
        val live = SearchClient { query, filters ->
            val answer = GraphQLClient.fetch(SearchQuery(query.ifEmpty { null }.asOptional(), Optional.Present(filters.graphQL))).searchBeverages
            SearchResults(answer.hits.map { SearchHit(Wine.of(it.wine.wineListFields), it.matchedFields) }, answer.totalCount)
        }
    }
}
