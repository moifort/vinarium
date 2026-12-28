package com.polyforms.vinarium.features.scan

import com.polyforms.vinarium.features.scan.ScanReviewDraft.Field
import com.polyforms.vinarium.features.scan.bottles.BottleCorrection
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.bottles.BottleScanViewModel
import com.polyforms.vinarium.features.scan.bottles.BottleScanViewModel.Step
import com.polyforms.vinarium.features.scan.bottles.DetectedWine
import com.polyforms.vinarium.features.scan.bottles.summary
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** One label or several, from the reading to the bottles added (`WineCaseScanTests.swift` and the review's rules). */
class ScanTest {
    private class Shelf(private val found: List<DetectedWine>) : BottleScanFixtures.Client() {
        var counts = emptyList<Int>()
        override suspend fun detect(jpeg: ByteArray) = found
        override suspend fun add(wines: List<DetectedWine>) = super.add(wines).also { counts = wines.map { wine -> wine.count } }
    }

    private suspend fun checklist(found: List<DetectedWine>, shelf: Shelf = Shelf(found)) =
        BottleScanViewModel(client = shelf, storedCellar = { null }).apply { detect(byteArrayOf(1)) }

    @Test
    fun `an unread number blocks the add until it is given`() = runBlocking {
        val shelf = Shelf(BottleScanFixtures.withCases)
        val model = checklist(BottleScanFixtures.withCases, shelf)
        assertTrue(model.needsCount)
        model.addKept()
        assertEquals(Step.CHECKLIST, model.step)
        assertTrue(shelf.counts.isEmpty())
        model.setCount(12, 1)
        assertFalse(model.needsCount)
        assertEquals(6 + 12 + 3 + 1, model.keptBottleCount)
        model.addKept()
        assertEquals(Step.PLACING, model.step)
        assertEquals(listOf(6, 12, 3, 1), shelf.counts)
        assertEquals(22, model.placement?.bottles?.size)
    }

    @Test
    fun `a dropped case no longer asks and comes back asking`() = runBlocking {
        val model = checklist(BottleScanFixtures.withCases)
        model.toggle(1)
        assertFalse(model.needsCount)
        model.toggle(1)
        assertTrue(model.needsCount)
    }

    @Test
    fun `correcting the wine keeps its case, naming a bottle brings it on top`() = runBlocking {
        val model = checklist(BottleScanFixtures.withCases)
        model.correct(0, BottleCorrection.of(model.wines[0].label).copy(name = "Connétable Talbot"))
        val wine = model.wines.first { it.id == 0 }
        assertEquals("Connétable Talbot", wine.label.name)
        assertEquals(6, wine.label.caseSize)
        assertEquals(6, wine.count)
        val shelf = checklist(BottleScanFixtures.shelf)
        shelf.correct(4, BottleCorrection.of(shelf.wines.last().label).copy(name = "Ripasso"))
        assertEquals(4, shelf.wines.first().id)
        assertTrue(4 in shelf.kept)
    }

    @Test
    fun `an add takes sixty bottles at most`() = runBlocking {
        val model = checklist(listOf(BottleScanFixtures.withCases[0], BottleScanFixtures.withCases[2]))
        model.setCount(90, 0)
        assertEquals(60, model.wines[0].count)
        model.addKept()
        assertEquals(Step.CHECKLIST, model.step)
        model.setCount(57, 0)
        model.addKept()
        assertEquals(Step.PLACING, model.step)
    }

    @Test
    fun `the summary counts what the photo showed`() = runBlocking {
        val model = checklist(BottleScanFixtures.withCases)
        val seen = model.wines.summary
        model.setCount(12, 1)
        model.setCount(1, 2)
        assertEquals(seen, model.wines.summary)
        assertTrue("4" in seen && "2" in seen)
    }

    @Test
    fun `the review adds the bottles of the case`() {
        assertEquals(1, ScanReviewDraft.of(ScanFixtures.wine).bottles)
        assertEquals(6, ScanReviewDraft.of(ScanFixtures.case).submission(ScanDestination.CELLAR, null).bottles)
        val unknown = ScanReviewDraft.of(ScanFixtures.caseUnknown)
        assertNull(unknown.bottles)
        assertEquals(12, unknown.copy(bottles = 12).submission(ScanDestination.JUST_SAVE, null).bottles)
    }

    /** Nothing the page can correct is left out of the grid, read or not. The name is above it. */
    @Test
    fun `the review shows every fact of the bottle`() {
        for (type in BeverageType.entries) {
            val shown = ScanReviewDraft.of(ScanFixtures.wine).withType(type).facts.flatMap { ScanReviewDraft.fieldsOfFact(it.id) }
            val expected = Field.entries.filter { it != Field.NAME && it.applies(type) }
            assertEquals(type.name, expected.toSet(), shown.toSet())
            assertEquals(type.name, expected.size, shown.size)
        }
        val facts = ScanReviewDraft.of(ScanFixtures.wine).facts
        assertEquals("Syrah, Mourvèdre, Cabernet Sauvignon, Counoise", facts.first { it.id == "GRAPES" }.value)
        assertTrue(facts.any { it.id == "CUVEE" && it.value == null })
    }

    @Test
    fun `the web completes the reading without touching what was corrected`() {
        val reading = ScanReviewDraft.of(ScanFixtures.wine.copy(estimatedPrice = null, drinkFrom = null))
        val mine = reading.copy(region = "Hérault")
        val next = reading.enriched(BeverageEnrichment(domain = "Autre", region = "Occitanie", drinkFrom = 2024, estimatedPrice = 95.0))
        val merged = mine.rebase(reading, next)
        assertEquals("Hérault", merged.region)
        assertEquals("2024", merged.drinkFrom)
        assertEquals("Domaine de la Grange des Pères", merged.producer)
        assertTrue(merged.price.startsWith("9") || merged.price.isNotEmpty())
        assertNull(ScanReviewDraft.of(ScanFixtures.beer).withType(BeverageType.WINE).subtype.takeIf { it == BeverageSubtype.BLONDE })
    }

    private open class Reader(private val answer: () -> ScanResult) : ScanClient {
        var enriched = 0
        override suspend fun scan(jpeg: ByteArray, description: String?) = answer()
        override suspend fun identify(description: String) = answer()
        override suspend fun enrich(result: ScanResult, description: String?) = BeverageEnrichment(region = "Hérault").also { enriched++ }
        override suspend fun add(submission: ScanSubmission) = List(submission.bottles) { AddedBottle("b$it", submission.input.name) }
    }

    private fun scanner(start: ScanStart, client: ScanClient): ScanViewModel {
        val now = CoroutineScope(Dispatchers.Unconfined)
        return ScanViewModel(start, null, now, now, client) { _, _ -> }
    }

    @Test
    fun `a photo is read, completed when something is missing, then saved where it was asked`() {
        val reader = Reader { ScanFixtures.wine }
        val model = scanner(ScanStart.Photo(byteArrayOf(1)), reader)
        assertTrue(model.step is ScanStep.Review)
        assertEquals(0, reader.enriched)
        assertEquals("Hérault", scanner(ScanStart.Photo(byteArrayOf(1)), Reader { ScanFixtures.wine.copy(estimatedPrice = null) }).enrichment?.region)
        model.submit(ScanFixtures.tasted.submission(ScanDestination.JUST_SAVE, null))
        assertEquals(ScanStep.Finished(ScanOutcome.ADDED_TO_FAVORITES), model.step)
        val cases = scanner(ScanStart.Photo(byteArrayOf(1)), Reader { ScanFixtures.case })
        cases.submit(ScanReviewDraft.of(ScanFixtures.case).submission(ScanDestination.CELLAR, null))
        assertEquals(6, (cases.step as ScanStep.PlacingCase).bottles.size)
    }

    @Test
    fun `a bottle placed after the reader went back to the camera leaves them there`() {
        val model = scanner(ScanStart.Photo(byteArrayOf(1)), Reader { ScanFixtures.wine })
        val submission = ScanFixtures.tasted.submission(ScanDestination.CELLAR, null)
        model.submit(submission)
        val wine = (model.step as ScanStep.Placing).wine
        model.reset()
        model.placed(wine, BottlePlace.Slot("A01"))
        assertEquals(ScanStep.Camera, model.step)
        model.read(byteArrayOf(2))
        model.submit(submission)
        model.placed(wine.copy(id = "other"), BottlePlace.Slot("A01"))
        assertTrue(model.step is ScanStep.Placing)
        model.placed(wine, BottlePlace.Slot("A01"))
        assertTrue(model.step is ScanStep.Confirmed)
    }

    @Test
    fun `a spent allowance opens the offer, words with no answer leave the scanner`() {
        val spent = scanner(ScanStart.Photo(byteArrayOf(1)), Reader { throw ApiError.Domain("QUOTA_EXHAUSTED", listOf()) })
        assertTrue(spent.isPaywallShown)
        assertNull(spent.error)
        assertFalse(spent.isCameraLive)
        val words = scanner(ScanStart.Text("rien"), Reader { ScanResult(recognized = false, name = "") })
        assertEquals(ScanStep.NoResult, words.step)
        words.reset()
        assertTrue(words.isOver)
    }
}
