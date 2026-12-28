package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.BottlePlace
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Putting a bottle in a cellar, and a new cellar in the household. */
class PlacementTest {
    private val racks = CellarSummary("racks", "Cuisine", isPrimary = true, rows = 1, cols = 3)
    private val cupboard = CellarSummary("open", "Placard", isPrimary = false, isOpen = true)

    private class Server(private val cellars: List<CellarSummary>, private val refusal: Exception? = null, private val isGone: (String?) -> Boolean = { false }) : CellarClientStub() {
        val placed = mutableListOf<Destination>()
        val created = mutableListOf<CellarSize?>()
        override suspend fun grid(withSuggestion: Boolean, cellarID: String?): CellarGrid {
            if (isGone(cellarID)) throw ApiError.Domain("NOT_FOUND", listOf())
            return CellarGrid(cellars, emptyList(), 1, 3, "A2")
        }

        override suspend fun place(bottleID: String, to: Destination) {
            refusal?.let { throw it }
            placed += to
        }

        override suspend fun create(name: String, size: CellarSize?): CellarSummary {
            refusal?.let { throw it }
            created += size
            return CellarSummary("new", name, isPrimary = false, isOpen = size == null)
        }
    }

    @Test
    fun `a slot known beforehand is filled without asking, a refusal opens the grid`() = runBlocking {
        val target = SlotTarget("racks", "Cuisine", "A", 2)
        val server = Server(listOf(racks))
        assertEquals(BottlePlace.Slot("A2"), CellarPlacementModel("w", target, initialCellarID = null, client = server).placeStraight())
        assertEquals(listOf(Destination.Slot("A", 2, "racks")), server.placed)
        val refused = CellarPlacementModel("w", target, initialCellarID = null, client = Server(listOf(racks), IllegalStateException()))
        assertTrue(refused.goesStraight)
        assertNull(refused.placeStraight())
        assertFalse(refused.goesStraight)
    }

    @Test
    fun `the free slots are offered, a cellar without slots takes the bottle whole`() = runBlocking {
        val server = Server(listOf(racks, cupboard))
        val model = CellarPlacementModel("w", initialCellarID = null, client = server).apply { load() }
        assertEquals(3, model.rows[0].slots.size)
        assertEquals("A2", model.suggestion)
        assertEquals(BottlePlace.Slot("A3"), model.place(GridSlot(0, 2)))
        model.select("open")
        model.load()
        assertTrue(model.rows.isEmpty())
        assertEquals(BottlePlace.Cellar("Placard"), model.place(null))
        assertEquals(listOf(Destination.Slot("A", 3, "racks"), Destination.Open("open")), server.placed)
    }

    @Test
    fun `a cellar deleted since gives way to the primary one`() = runBlocking {
        val model = CellarPlacementModel("w", initialCellarID = "gone", client = Server(listOf(racks), isGone = { it == "gone" }))
        model.load()
        assertNull(model.cellarID)
        model.load()
        assertEquals("racks", model.shown?.id)
    }

    @Test
    fun `a new cellar needs a name, then slots or not`() = runBlocking {
        val server = Server(emptyList())
        val model = NewCellarViewModel(server)
        model.next()
        assertEquals(NewCellarViewModel.Step.NAME, model.step)
        model.name = " Garage "
        model.next()
        assertEquals(NewCellarViewModel.Step.LAYOUT, model.step)
        assertEquals("Garage", (model.submit(isOpen = true) as NewCellarViewModel.Outcome.Created).cellar.name)
        model.next()
        model.next()
        model.rows = 4
        model.submit(isOpen = false)
        assertEquals(listOf(null, CellarSize(4, 8, 1)), server.created)
    }

    @Test
    fun `a plan lapsed since brings the offer up, anything else is said`() = runBlocking {
        fun model(refusal: Exception) = NewCellarViewModel(Server(emptyList(), refusal)).apply { name = "Garage" }
        val lapsed = model(CellarRefusal("Premium", needsPremium = true))
        assertEquals(NewCellarViewModel.Outcome.PremiumRequired, lapsed.submit(isOpen = true))
        assertNull(lapsed.error)
        val failing = model(IllegalStateException())
        assertEquals(NewCellarViewModel.Outcome.Failed, failing.submit(isOpen = true))
        assertNotNull(failing.error)
    }
}
