package com.polyforms.vinarium.features.search

import com.polyforms.vinarium.graphql.type.SearchMatchedField
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import java.time.Instant
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class SearchTest {
    private fun hit(id: String, vararg matched: SearchMatchedField, inCellar: Boolean = false, drunk: Boolean = false) =
        SearchHit(Wine(id, id, isInCellar = inCellar, consumedDate = if (drunk) Instant.EPOCH else null), matched.toList())

    @Test
    fun `a wine matched through a person alone lands in that person's section`() {
        assertEquals(SearchSection.GIFTED, hit("a", SearchMatchedField.GIFTED_BY, inCellar = true).section)
        assertEquals(SearchSection.RECOMMENDED, hit("a", SearchMatchedField.RECOMMENDER).section)
        assertEquals(SearchSection.TASTED_WITH, hit("a", SearchMatchedField.TASTING_CONTACT, drunk = true).section)
        assertEquals(SearchSection.IN_CELLAR, hit("a", SearchMatchedField.GIFTED_BY, SearchMatchedField.NAME, inCellar = true).section)
        assertEquals(SearchSection.CONSUMED, hit("a", drunk = true).section)
        assertEquals(SearchSection.OTHER, hit("a").section)
    }

    @Test
    fun `sections keep their order and the server's own inside`() {
        val results = SearchResults(listOf(hit("a", drunk = true), hit("b", inCellar = true), hit("c", drunk = true)), 3)
        assertEquals(listOf(listOf("b"), listOf("a", "c")), results.groups.map { group -> group.wines.map { it.id } })
    }

    @Test
    fun `only the last question's answer shows, asked once`() = runTest {
        val asked = mutableListOf<String>()
        val slow = CompletableDeferred<SearchResults>()
        val model = SearchViewModel(this) { query, _ ->
            asked += query
            if (query == "mar") slow.await() else SearchResults(listOf(hit(query)), 1)
        }
        model.type("m")
        model.type("mar")
        testScheduler.advanceTimeBy(SearchViewModel.PAUSE + 1)
        model.type("margaux")
        slow.complete(SearchResults(listOf(hit("late")), 1))
        assertTrue(model.isLoading)
        advanceUntilIdle()
        assertEquals(listOf("mar", "margaux"), asked)
        assertEquals("margaux", model.results.hits.single().wine.id)
        assertFalse(model.isLoading)
    }

    @Test
    fun `without text nor filter nothing is asked`() = runTest {
        val model = SearchViewModel(this) { _, _ -> SearchResults(listOf(hit("a")), 1) }
        model.turn(SearchFilters(colors = setOf(WineColor.RED)))
        advanceUntilIdle()
        assertEquals(1, model.results.total)
        model.turn(SearchFilters())
        advanceUntilIdle()
        assertEquals(SearchResults(), model.results)
        assertFalse(model.isLoading)
    }
}
