package com.polyforms.vinarium.features.scan

import com.polyforms.vinarium.features.cellar.Destination
import com.polyforms.vinarium.features.scan.bottles.BottlePlacementViewModel
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.bottles.BottleToPlace
import com.polyforms.vinarium.features.scan.bottles.CellarSlots
import com.polyforms.vinarium.features.wines.WineDetail
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** The bottles of a wine case, set down whole or slot by slot (`CasePlacementTests.swift`). */
class CasePlacementTest {
    private data class Call(val bottle: String, val spot: Destination, val isMove: Boolean)

    private class Server(private val plan: CellarSlots = BottleScanFixtures.plan) : BottleScanFixtures.Client() {
        val calls = mutableListOf<Call>()
        var refused: String? = null
        override suspend fun plan(cellarID: String?) = if (cellarID == cupboard.id) CellarSlots(plan.cellars, true, 1, 1, emptySet()) else plan
        override suspend fun place(bottleID: String, spot: Destination, isMove: Boolean) {
            if (refused == bottleID) {
                refused = null
                error("refused")
            }
            calls += Call(bottleID, spot, isMove)
        }
    }

    /** A loose bottle, a case of three, then another loose bottle. */
    private val batch = listOf(bottle("first", 0)) + List(3) { bottle("case-$it", 1, cases = 1) } + bottle("last", 2)

    private fun bottle(id: String, line: Int, cases: Int = 0) = BottleToPlace(id, line, null, "", WineDetail(id, id), cases)

    private suspend fun placement(server: Server, bottles: List<BottleToPlace> = batch) = BottlePlacementViewModel(bottles, null, server).apply { load() }

    @Test
    fun `a case goes whole beside the slots`() = runBlocking {
        val server = Server()
        val model = placement(server)
        assertFalse(model.isWhole)
        model.place()
        assertTrue(model.isWhole)
        assertEquals(1..3, model.group)
        val taken = model.plan?.occupied
        model.place()
        assertEquals(taken, model.plan?.occupied)
        assertEquals("last", model.current?.id)
        assertEquals(List(3) { Call("case-$it", Destination.BesideSlots("bas"), false) }, server.calls.drop(1))
        model.skip()
        assertTrue(model.isFinished)
        val wine = model.placed[1]
        assertEquals(1, wine.cases)
        assertTrue(wine.placements.size == 3 && wine.placements.all { it.inCase })
    }

    @Test
    fun `a full cellar still takes a case`() = runBlocking {
        val model = placement(Server(CellarSlots(BottleScanFixtures.cellars, false, 1, 1, setOf("A1"))), batch.slice(1..3))
        assertTrue(model.isWhole)
        assertFalse(model.canUnpack)
        model.place()
        assertTrue(model.isFinished)
        assertEquals(3, model.placements.size)
    }

    @Test
    fun `a failure halfway is finished by the retry`() = runBlocking {
        val server = Server().apply { refused = "case-1" }
        val model = placement(server, batch.slice(1..3))
        model.place()
        assertTrue(model.placeFailed)
        assertFalse(model.isFinished)
        assertEquals(0..2, model.group)
        model.place()
        assertTrue(model.isFinished)
        assertEquals(listOf("case-0", "case-1", "case-2"), server.calls.map { it.bottle })
        assertTrue(server.calls.none { it.isMove })
    }

    @Test
    fun `going back returns to the whole case and moves it`() = runBlocking {
        val server = Server()
        val model = placement(server)
        model.skip()
        model.place()
        model.back()
        assertEquals(1..3, model.group)
        model.show(cupboard.id)
        model.place()
        assertEquals(listOf(true, true, true), server.calls.takeLast(3).map { it.isMove })
        assertEquals(Destination.Open(cupboard.id), server.calls.last().spot)
    }

    @Test
    fun `an emptied case takes slots and the rest can stay in it`() = runBlocking {
        val model = placement(Server())
        model.skip()
        model.unpack()
        assertEquals(1..1, model.group)
        assertTrue(model.canRepack)
        model.place()
        assertEquals("case-1", model.current?.id)
        model.repack()
        assertEquals(2..3, model.group)
        model.place()
        assertEquals(listOf(false, true, true), model.placed[1].placements.map { it.inCase })
        // Back over the case, then over the bottle that left it, then over the first one.
        model.back()
        assertEquals(2..3, model.group)
        model.back()
        assertEquals(1..1, model.group)
        assertEquals("A2", model.selected)
        model.back()
        assertEquals(0, model.index)
    }

    @Test
    fun `a case left for later waits whole`() = runBlocking {
        val model = placement(Server())
        model.skip()
        model.skip()
        assertEquals("last", model.current?.id)
        assertTrue(model.placements.isEmpty())
    }

    private companion object {
        val cupboard = BottleScanFixtures.cellars[1]
    }
}
