package com.polyforms.vinarium.features.wines

import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.shared.bestPattern
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class WineDetailModelTest {
    @Before
    fun setUp() {
        bestPattern = { _, skeleton -> skeleton }
        Dispatchers.setMain(UnconfinedTestDispatcher())
    }

    @After
    fun tearDown() = Dispatchers.resetMain()

    /** Reads the wine it was given as each request leaves, and answers when told to. */
    private class Server(var wine: WineDetail) : WineClient {
        var gate = CompletableDeferred(Unit)
        val saved = mutableListOf<TastingEntry?>()
        val changes = mutableListOf<WineChange?>()
        var refusal: Exception? = null

        override suspend fun detail(id: String): Pair<WineDetail, List<CellarSummary>> {
            val read = wine
            gate.await()
            return read to emptyList()
        }

        override suspend fun save(id: String, change: WineChange?, tasting: TastingEntry?, gift: GiftDraft?, recommendation: RecommendationEntry?): WineDetail {
            refusal?.let { throw it }
            changes += change
            saved += tasting
            wine = wine.copy(consumption = (wine.consumption ?: WineDetail.Consumption(null, null, null, emptyList(), false)).let { it.copy(rating = tasting?.rating ?: it.rating, isFavorite = tasting?.isFavorite ?: it.isFavorite) })
            return wine
        }

        override suspend fun list(filters: WineListFilters, limit: Int, after: String?): WinePage = error("unused")
        override suspend fun comment(id: String, text: String?): WineDetail = error("unused")
        override suspend fun delete(id: String): Unit = error("unused")
        override suspend fun consume(id: String, tasting: TastingEntry): Unit = error("unused")
        override suspend fun give(id: String, gift: GiftDraft): Unit = error("unused")
        override suspend fun people(): List<KnownPerson> = error("unused")
    }

    private fun server(id: String) = Server(WineDetailFixtures.wine().copy(id = id, consumption = null))
    private fun page(server: Server) = WineDetailModel(server.wine.id, null, server, CompanionPhotoCache(null))

    @Test
    fun `a read started before an edit undoes it neither on the page nor when it opens again`() = runBlocking {
        val server = server("race")
        page(server).load(isForced = false)
        val model = page(server)
        server.gate = CompletableDeferred()
        val late = launch(Dispatchers.Unconfined) { model.load(isForced = false) }
        model.rate(4)
        server.gate.complete(Unit)
        late.join()
        assertEquals(4, model.detail?.consumption?.rating)
        assertEquals(4, WineDetailCache.entry("race")?.detail?.consumption?.rating)
        assertEquals(4, page(server).detail?.consumption?.rating)
    }

    @Test
    fun `the heart sends itself alone, and comes back when it is refused`() = runBlocking {
        val server = server("heart")
        val model = page(server)
        model.load(isForced = false)
        model.toggleFavorite()
        assertTrue(model.isFavorite)
        assertEquals(listOf<TastingEntry?>(TastingEntry(isFavorite = true)), server.saved)
        server.refusal = IllegalStateException("panne")
        model.toggleFavorite()
        assertTrue(model.isFavorite)
        assertFalse(model.isSavingInPlace)
        assertNotNull(model.action.message)
    }

    @Test
    fun `a sheet saves only what was touched`() = runBlocking {
        val server = server("sheet")
        val model = page(server)
        model.load(isForced = false)
        val initial = WineEditFields.of(checkNotNull(model.detail), emptyMap())
        val edited = initial.copy(name = "Autre nom")
        assertTrue(model.save(WineEditSubmission(edited, edited.change(initial), WineContactPhotos())))
        assertEquals("Autre nom", server.changes.single()?.name)
        assertEquals(listOf<TastingEntry?>(null), server.saved)
    }

    @Test
    fun `a file larger than what the server takes is not read whole`() {
        assertEquals(5, ByteArray(100_000).inputStream().readUpTo(5).size)
        assertEquals(100_000, ByteArray(100_000).inputStream().readUpTo(200_000).size)
    }
}
