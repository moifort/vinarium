package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.features.cellar.CaveRails.FreeSlots
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.Wine
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import com.polyforms.vinarium.features.ProjectArtwork
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** The rails of the cave and what is read for them (`CellarGridTests.swift`). */
class CellarGridTest {
    init {
        ProjectArtwork.install()
    }

    private val racks = CellarSummary("racks", "Cuisine", isPrimary = true, rows = 2, cols = 3, placedCount = 2)
    private val full = CellarSummary("full", "Garage", isPrimary = false, rows = 1, cols = 1, placedCount = 1)
    private val empty = CellarSummary("empty", "Neuve", isPrimary = false, rows = 1, cols = 2)
    private val wide = CellarSummary("wide", "Large", isPrimary = true, rows = 1, cols = 16)
    private val filled = listOf(Triple("racks", 0, 0), Triple("racks", 1, 1), Triple("full", 0, 0))

    private fun cuvee(index: Int, slots: List<CuveeSlot> = emptyList()) = CellarCuvee("wine-$index", Wine("wine-$index", "wine-$index", isInCellar = true), slots)

    private fun rails(cellars: List<CellarSummary>, selected: String? = null, freeOnly: Boolean, knows: Boolean = true, filled: List<Triple<String, Int, Int>> = this.filled) = CaveRails.of(
        filled.mapIndexed { index, (cellar, row, col) -> CaveCard.of(cuvee(index, listOf(CuveeSlot("wine-$index", cellar, row, col, rowLetter(row), col + 1)))) }
            .filter { selected == null || it.slots[0].cellarID == selected },
        cellars, selected, freeOnly, knows,
    )

    private fun bottles(entries: List<CaveRails.Entry>) = entries.map { "${it.position} ${(it.content as CaveRails.Content.Bottle).bottleID}" }

    /** Answers with what the test says, page by page. */
    private class Pages(private val overview: suspend (String?) -> CellarOverview, private val more: (String?) -> CuveesPage = { error("The cave asked for a second page") }) : CellarClientStub() {
        override suspend fun overview(limit: Int, cellarID: String?) = overview.invoke(cellarID)
        override suspend fun cuvees(limit: Int, after: String?, cellarID: String?) = more(after)
    }

    private val scope = CoroutineScope(Dispatchers.Unconfined)

    @Test
    fun `a page that holds everything is the only one asked`() = runBlocking {
        val wines = List(45) { cuvee(it) }
        val model = CellarGridModel(scope, Pages({ CellarOverview(listOf(racks, full), CuveesPage(wines, false)) }), CellarSnapshot(emptyList(), listOf(racks, full)))
        model.load()
        assertEquals(45, model.cards.size)
        assertFalse(model.hasMore)
    }

    @Test
    fun `free slots alone keep each row`() {
        assertEquals(listOf(3, 3), rails(listOf(racks, full), "racks", freeOnly = false).rows.map { it.entries.size })
        val free = rails(listOf(racks, full), "racks", freeOnly = true)
        assertEquals(FreeSlots.Count(4), free.freeSlots)
        assertEquals(listOf("A", "B"), free.rows.map { it.label })
        assertEquals(listOf(listOf("02", "03"), listOf("01", "03")), free.rows.map { row -> row.entries.map { it.position } })
    }

    @Test
    fun `across cellars free slots add up and each cellar says why it has none`() {
        val free = rails(listOf(racks, full, CellarFixtures.cupboard, empty), freeOnly = true)
        assertEquals(FreeSlots.Count(6), free.freeSlots)
        assertEquals(listOf(null, CaveRails.Note.FULL, CaveRails.Note.SLOTLESS, null), free.cellars.map { it.note })
        assertEquals(listOf("A02–03", "B01", "B03"), free.cellars[0].entries.map { it.position })
    }

    @Test
    fun `a full cellar keeps its bottles when only free slots are asked`() {
        val shown = rails(listOf(racks, full), "full", freeOnly = true)
        assertEquals(FreeSlots.Full, shown.freeSlots)
        assertEquals(1, shown.rows.single().entries.size)
    }

    @Test
    fun `what cannot be counted is not`() {
        assertEquals(FreeSlots.Uncounted, rails(listOf(empty), freeOnly = false, filled = emptyList()).freeSlots)
        assertEquals(FreeSlots.Uncounted, rails(listOf(CellarFixtures.cupboard, racks), "placard", freeOnly = true).freeSlots)
        // The server's count stands in until every bottle is known.
        val partial = rails(listOf(racks, full), freeOnly = true, knows = false, filled = filled.take(1))
        assertEquals(FreeSlots.Count(4), partial.freeSlots)
        assertTrue(partial.cellars.isEmpty())
    }

    @Test
    fun `a wide cellar gathers neighbouring free slots`() {
        val free = rails(listOf(wide), freeOnly = true, filled = listOf(Triple("wide", 0, 3)))
        assertEquals(FreeSlots.Count(15), free.freeSlots)
        assertEquals(listOf("01–03", "05–16"), free.rows.single().entries.map { it.position })
    }

    @Test
    fun `each card shows the price of its own bottle`() {
        fun prices(cellar: CellarSummary, vararg euros: Double?): List<String> {
            val slots = euros.mapIndexed { col, price -> CuveeSlot("b$col", cellar.id, 0, col, "A", col + 1, price = price) }
            return CaveRails.of(listOf(CaveCard.of(cuvee(0, slots))), listOf(cellar), cellar.id, false, false).rows.flatMap { it.entries }.map {
                val bottle = it.content as CaveRails.Content.Bottle
                "${it.position} ${bottle.bottleID} ${bottle.card.price}"
            }
        }
        val (low, high) = Money.formatted(32.0, 0) to Money.formatted(45.0, 0)
        assertEquals(listOf("01 b0 $low", "02 b1 $high", "03 b2 null"), prices(racks, 32.0, 45.0, null))
        // Neighbours share a card only at the same price.
        assertEquals(listOf("01–02 b0 $low", "03 b2 $high", "04 b3 $low"), prices(wide, 32.0, 32.0, 45.0, 32.0))
        assertNull(CaveCard.priceTag(0.0))
    }

    @Test
    fun `a bottle beside the first opens as itself`() {
        val slots = listOf(250.0, 310.0, null).mapIndexed { col, price -> CuveeSlot("b$col", "racks", 0, col, "A", col + 1, price = price) }
        val model = CellarGridModel(scope, Pages({ error("unused") }), CellarSnapshot(listOf(cuvee(0, slots)), listOf(racks)))
        assertEquals(listOf("b0", "b1", "b2"), slots.map { model.wine(it.beverageID)?.id })
        assertEquals("A" to 2, model.wine("b1")?.let { it.cellarRowLabel to it.cellarColLabel })
        assertEquals(310.0, model.wine("b1")?.purchasePrice)
        assertNull(model.wine("b2")?.purchasePrice)
        assertNull(model.wine("gone"))
    }

    @Test
    fun `each bottle has its card at its slot without a search`() {
        val pavillon = listOf(CaveCard.of(CellarFixtures.wines[0]))
        fun shown(cellarID: String?, search: CaveSearch = CaveSearch()) = CaveRails.of(pavillon, CellarFixtures.cellars, cellarID, false, false, search)
        assertEquals(listOf("01 pavillon-1", "05 pavillon-2", "02 pavillon-3"), shown("bas").rows.flatMap { bottles(it.entries) })
        // Past twelve rows or columns, neighbours of the same wine share a card.
        assertEquals(listOf("01–03 pavillon-5"), shown("large").rows.flatMap { bottles(it.entries) })
        val all = shown(null).cellars.associate { it.cellar.id to bottles(it.entries) }
        assertEquals(listOf("A01 pavillon-1", "A05 pavillon-2", "B02 pavillon-3"), all["bas"])
        assertEquals(listOf("C08–10 pavillon-8", "M63–64 pavillon-11", "X92 pavillon-13"), all["reserve"])
        assertEquals(3, shown("bas", CaveSearch(text = "pavillon")).results?.single()?.lines?.single()?.slots?.size)
    }

    @Test
    fun `wine cases stand on their own rail and leave the slots free`() {
        val cards = CellarFixtures.withCases.map(CaveCard::of)
        fun shown(search: CaveSearch = CaveSearch(), freeOnly: Boolean = false) = CaveRails.of(cards, CellarFixtures.cellars.take(1), null, freeOnly, true, search)
        val all = shown()
        assertEquals(setOf(6, 11), all.cases?.entries?.map { it.count }?.toSet())
        assertFalse(all.rows.flatMap { it.entries }.any { it.isCase })
        // A case takes no slot, whatever the row and column it carries.
        assertEquals(FreeSlots.Count(30 - cards.flatMap { it.slots }.count { it.hasSlot }), all.freeSlots)
        assertNull(shown(freeOnly = true).cases)
        val line = shown(CaveSearch(text = "tempier")).results!!.single().lines.single()
        assertEquals(11, line.cased)
        assertEquals(listOf("B1"), line.stock.positions)
        val both = CaveRails.of(cards + CellarFixtures.spirits.map(CaveCard::of), CellarFixtures.cellars.take(1) + CellarFixtures.cupboard, null, false, true)
        assertEquals(listOf(2, 0), both.cellars.map { rail -> rail.entries.count { it.isCase } })
    }

    /** Hiding the bottles needs them all, or a slot not loaded yet would pass for free; a bottle on a page not read cannot be found. */
    @Test
    fun `free slots alone and a search read the rest first`() = runBlocking {
        val wines = List(3) { cuvee(it) }
        fun model() = CellarGridModel(
            scope, Pages({ CellarOverview(listOf(racks, full), CuveesPage(wines.take(1), true)) }) { after ->
                assertEquals("wine-0", after)
                CuveesPage(wines.drop(1), false)
            },
            CellarSnapshot(emptyList(), listOf(racks, full)),
        )
        val free = model()
        free.load()
        assertFalse(free.knowsFreeSlots)
        free.showFreeOnly(true)
        assertTrue(free.knowsFreeSlots)
        assertEquals(3, free.cards.size)
        val searched = model()
        searched.load()
        searched.startSearch()
        assertEquals(3, searched.cards.size)
    }

    @Test
    fun `a cellar gone falls back on all of them`() = runBlocking {
        val model = CellarGridModel(
            scope, Pages({ cellarID ->
                if (cellarID != null) throw ApiError.Domain("NOT_FOUND", emptyList())
                CellarOverview(listOf(racks), CuveesPage(listOf(cuvee(0)), false))
            }),
            CellarSnapshot(emptyList(), listOf(racks, full), cellarID = "full"),
        )
        model.load()
        assertNull(model.selectedID)
        assertEquals(listOf(racks), model.cellars)
        assertEquals(1, model.cards.size)
    }

    /** The home's tile picks the cellar and checks the free slots; the visit loads once. */
    @Test
    fun `the home opens the cave on a cellar's free slots`() = runBlocking {
        val asked = mutableListOf<String?>()
        val placed = cuvee(1, listOf(CuveeSlot("wine-1", racks.id, 0, 0, "A", 1)))
        val model = CellarGridModel(
            scope, Pages({ cellarID ->
                asked += cellarID
                CellarOverview(listOf(racks, full), CuveesPage(listOf(placed), false))
            }),
            CellarSnapshot(listOf(cuvee(0)), listOf(racks, full)),
        )
        model.find(CaveSearch(text = "margaux"))
        model.open(CaveOpening(racks.id, freeOnly = true))
        assertEquals(racks.id, model.selectedID)
        assertTrue(model.freeOnly)
        assertEquals(CaveSearch(), model.search)
        assertEquals("the visit of the tab loads, not the opening", emptyList<String?>(), asked)
        model.load()
        assertEquals(listOf<String?>(racks.id), asked)
        assertEquals(FreeSlots.Count(5), model.rails.freeSlots)
        model.open(CaveOpening())
        assertNull(model.selectedID)
        assertFalse(model.freeOnly)
    }

    /** The same cellar again, larger than a page: the filter leaves the rest to the visit. */
    @Test
    fun `reopening the same cellar fetches nothing itself`() = runBlocking {
        // `Pages` refuses a second page, which the filter would ask for.
        val model = CellarGridModel(scope, Pages({ CellarOverview(listOf(racks, full), CuveesPage(listOf(cuvee(0)), true)) }), CellarSnapshot(emptyList(), listOf(racks, full)))
        model.load()
        model.open(CaveOpening(freeOnly = true))
        assertTrue(model.freeOnly)
        assertTrue(model.hasMore)
        assertFalse(model.loadMoreFailed)
    }
}
