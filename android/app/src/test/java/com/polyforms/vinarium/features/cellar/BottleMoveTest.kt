package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.features.ProjectArtwork
import com.polyforms.vinarium.features.cellar.BottleMoveModel.Phase
import com.polyforms.vinarium.features.cellar.BottleMoveModel.Purpose
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Moving a bottle: the cellar drawn, the route, the time to undo, and what a refusal gives back (`BottleMoveTests.swift`). */
class BottleMoveTest {
    init {
        ProjectArtwork.install()
    }

    private val bas = CellarSummary("bas", "Cave du bas", isPrimary = true, rows = 3, cols = 4)
    private val garage = CellarSummary("garage", "Garage", isPrimary = false, rows = 2, cols = 4)
    private val placard = CellarSummary("placard", "Placard", isPrimary = false, isOpen = true, rows = 1, cols = 1)
    private val a1 = GridSlot(0, 0)
    private val c1 = GridSlot(2, 0)

    private fun bottle(id: String, name: String, domain: String? = null, color: WineColor = WineColor.RED, type: BeverageType = BeverageType.WINE, subtype: BeverageSubtype? = null) =
        MoveBottle.of(Wine(id, name, type, color.takeIf { type == BeverageType.WINE }, subtype, domain, 2020.takeIf { type == BeverageType.WINE }, isInCellar = true))

    private val pavillon = bottle("p1", "Pavillon Rouge", "Château Margaux")
    private val charmes = bottle("c1", "Les Charmes", "Domaine Roulot", WineColor.WHITE)
    private val whisky = bottle("w1", "Lagavulin", type = BeverageType.SPIRIT, subtype = BeverageSubtype.WHISKY)

    private fun grid(vararg slots: Pair<GridSlot, MoveBottle>, cellars: List<CellarSummary> = listOf(bas), cellar: CellarSummary = bas, loose: List<MoveBottle> = emptyList()) =
        MoveGrid(cellars, cellar, if (cellar.isOpen) 0 else cellar.rows, if (cellar.isOpen) 0 else cellar.cols, mapOf(*slots), loose)

    private fun at(cellar: CellarSummary, slot: GridSlot? = null) = MovePlace(cellar.id, slot)

    /** Serves the grids in turn, then the last one, and keeps what is written. */
    private class Server(private vararg val grids: MoveGrid?, private val refusal: Exception? = null) : BottleMoveClient {
        var reads = 0
        val moves = mutableListOf<Pair<String, MovePlace>>()
        override suspend fun grid(cellarID: String?): MoveGrid? {
            reads += 1
            return grids.filter { it == null || it.cellar.id == (cellarID ?: "bas") }.let { it.getOrElse(reads - 1) { _ -> it.last() } }
        }

        override suspend fun move(bottleID: String, to: MovePlace) {
            refusal?.let { throw it }
            moves += bottleID to to
        }
    }

    private val now = CoroutineScope(Dispatchers.Unconfined)

    /** The time to undo ends when the test says so. */
    private val undoTime = CompletableDeferred<Unit>()

    private fun model(client: BottleMoveClient, purpose: Purpose = Purpose.Place(pavillon, at(bas, a1)), cellars: List<CellarSummary> = listOf(bas), initial: String? = null) =
        BottleMoveModel(purpose, cellars, initial, client, now, sleep = { undoTime.await() })

    private fun side(slot: String?, cellar: CellarSummary? = null) = MoveRoute.Side(cellar?.let { MoveRoute.Cellar(it.id, it.displayName) }, slot)

    @Test
    fun `the route names a cellar once, and never the only one`() {
        val from = MoveRoute.End(at(bas, a1))
        assertEquals(MoveRoute(side("A01"), side("")), MoveRoute.of(from, MoveRoute.End("bas"), listOf(bas)))
        assertEquals(MoveRoute(side("A01"), side("C01"), true), MoveRoute.of(from, MoveRoute.End(at(bas, c1)), listOf(bas), true))
        val all = listOf(bas, garage, placard)
        assertEquals(MoveRoute(side("A01", bas), side("C01")), MoveRoute.of(from, MoveRoute.End(at(bas, c1)), all))
        assertEquals(MoveRoute(side("A01", bas), side("B03", garage)), MoveRoute.of(from, MoveRoute.End(at(garage, GridSlot(1, 2))), all))
        assertEquals(side(null, placard), MoveRoute.of(from, MoveRoute.End("placard"), all).to)
        assertEquals(MoveRoute(side(null, placard), side("", bas)), MoveRoute.of(MoveRoute.End(at(placard)), MoveRoute.End("bas"), all))
    }

    @Test
    fun `the rows answer to the free slots, a slot's name and a wine`() {
        val grid = grid(a1 to pavillon, GridSlot(1, 2) to charmes)
        assertEquals(10, grid.freeCount)
        assertEquals(listOf(3, 3, 4), grid.shownRows(freeOnly = true).map { it.slots.size })
        assertFalse(a1 in grid.shownRows(freeOnly = true)[0].slots)
        assertTrue(a1 in grid.shownRows(freeOnly = true, kept = a1)[0].slots)
        assertEquals(listOf(listOf(GridSlot(2, 1))), grid.shownRows(search = "c 02").map { it.slots })
        assertEquals(listOf(listOf(a1)), grid.shownRows(search = "chateau margaux").map { it.slots })
        assertEquals(listOf(4), grid.shownRows(search = "b").map { it.slots.size })
    }

    @Test
    fun `bottles without a slot are gathered by kind and by wine`() {
        val kinds = grid(cellar = placard, loose = listOf(whisky, charmes, whisky.copy(id = "w2"), pavillon)).looseKinds()
        assertEquals(listOf(pavillon, charmes, whisky).map { it.look.kind }, kinds.map { it.title })
        assertEquals(2, kinds.last().wines[0].count)
    }

    @Test
    fun `eight columns fit, a wider cellar scrolls`() {
        assertEquals(56f, MoveLayout.of(393f, 6).width)
        assertEquals(41f, MoveLayout.of(393f, 8).width)
        val wide = MoveLayout.of(393f, 100)
        assertTrue(wide.isWide && wide.width == 50f)
        assertEquals(0f, wide.offset(0, 100, 393f))
        assertTrue(wide.offset(47, 100, 393f) > 2000)
    }

    @Test
    fun `a free slot takes the bottle, written once the time to undo is over`() = runBlocking {
        val server = Server(grid(a1 to pavillon))
        val model = model(server).apply { load() }
        model.tap(c1)
        val move = (model.phase as Phase.Moved).move
        assertEquals(BottleMove(pavillon, at(bas, a1), at(bas, c1)), move)
        assertEquals(1, model.flight?.legs?.size)
        assertEquals(mapOf(c1 to pavillon), model.grid?.slots)
        assertTrue(server.moves.isEmpty())
        undoTime.complete(Unit)
        assertEquals(Phase.Finished(move), model.phase)
        assertEquals(listOf("p1" to at(bas, c1)), server.moves)
    }

    @Test
    fun `undoing an exchange gives everything back and writes nothing`() = runBlocking {
        val server = Server(grid(a1 to pavillon, GridSlot(0, 1) to charmes))
        val model = model(server).apply { load() }
        model.tap(GridSlot(0, 1))
        assertTrue(model.route.isExchange)
        assertEquals(mapOf(a1 to charmes, GridSlot(0, 1) to pavillon), model.grid?.slots)
        model.undo()
        assertEquals(Phase.Choosing, model.phase)
        assertEquals(mapOf(a1 to pavillon, GridSlot(0, 1) to charmes), model.grid?.slots)
        assertEquals(2, model.flight?.legs?.size)
        undoTime.complete(Unit)
        assertTrue(server.moves.isEmpty())
    }

    @Test
    fun `leaving the sheet writes a move without waiting`() = runBlocking {
        val server = Server(grid(a1 to pavillon))
        val model = model(server).apply { load() }
        model.tap(c1)
        model.writeNow()
        assertEquals(listOf("p1" to at(bas, c1)), server.moves)
        model.writeNow()
        assertEquals(1, server.moves.size)
    }

    @Test
    fun `another bottle of the same wine becomes the one to move`() = runBlocking {
        val twin = pavillon.copy(id = "p2")
        val model = model(Server(grid(a1 to pavillon, GridSlot(1, 1) to twin))).apply { load() }
        model.tap(GridSlot(1, 1))
        assertEquals(Phase.Choosing, model.phase)
        assertEquals("p2", model.ringedBottleID)
        assertEquals("B02", model.route.from.slot)
    }

    @Test
    fun `a slot taken meanwhile gives the bottle back and offers the exchange`() = runBlocking {
        val latour = bottle("n1", "Château Latour")
        val server = Server(grid(a1 to pavillon), grid(a1 to pavillon, c1 to latour))
        val model = model(server).apply { load() }
        model.tap(c1)
        undoTime.complete(Unit)
        assertEquals(Phase.Choosing, model.phase)
        assertEquals(latour, model.taken?.traded)
        assertEquals(latour, model.grid?.slots?.get(c1))
        assertTrue(server.moves.isEmpty())
        model.exchange()
        assertEquals(1, server.moves.size)
        assertTrue(model.phase is Phase.Finished)
    }

    @Test
    fun `an answer lost is read in the cellar, a refusal puts the bottle back`() = runBlocking {
        val before = grid(a1 to pavillon)
        val lost = model(Server(before, before, grid(c1 to pavillon), refusal = IllegalStateException())).apply { load() }
        lost.tap(c1)
        undoTime.complete(Unit)
        assertTrue(lost.phase is Phase.Finished)
        val refused = model(Server(before, refusal = IllegalStateException())).apply { load() }
        refused.tap(c1)
        assertEquals(Phase.Choosing, refused.phase)
        assertEquals(mapOf(a1 to pavillon), refused.grid?.slots)
        assertNotNull(refused.error)
    }

    @Test
    fun `a cellar without slots opens on another, stores a bottle and gives one`() = runBlocking {
        val cellars = listOf(bas, placard)
        val racks = grid(a1 to pavillon, cellars = cellars)
        val cupboard = grid(cellars = cellars, cellar = placard, loose = listOf(whisky))
        assertEquals("bas", model(Server(racks, cupboard), Purpose.Place(whisky, at(placard)), cellars).cellarID)

        val storing = model(Server(racks, cupboard), cellars = cellars).apply { load(); show("placard"); load(); store() }
        assertEquals(pavillon, storing.grid?.loose?.first())
        assertEquals(side(null, placard), storing.route.to)

        val filling = model(Server(racks, cupboard), Purpose.Fill(SlotTarget("bas", "Cave du bas", "C", 1)), cellars, "placard").apply { load(); take(whisky) }
        assertEquals(emptyList<MoveBottle>(), filling.grid?.loose)
        assertEquals(MoveRoute(side(null, placard), side("C01", bas)), filling.route)
    }

    @Test
    fun `a move written once the sheet is closed is still told`() = runBlocking {
        val written = mutableListOf<BottleMove>()
        val server = Server(grid(a1 to pavillon))
        val model = BottleMoveModel(Purpose.Place(pavillon, at(bas, a1)), listOf(bas), null, server, now, sleep = { undoTime.await() }, onWritten = { written += it })
        model.load()
        model.tap(c1)
        assertTrue(written.isEmpty())
        model.writeNow()
        assertEquals(listOf(pavillon.id to at(bas, c1)), server.moves)
        assertEquals(at(bas, c1), written.single().to)
    }

    @Test
    fun `a failed read says so, a deleted cellar gives way to the primary one`() = runBlocking {
        val failing = object : BottleMoveClient {
            override suspend fun grid(cellarID: String?): MoveGrid? = error("offline")
            override suspend fun move(bottleID: String, to: MovePlace) = Unit
        }
        assertTrue(model(failing).apply { load() }.loadFailed)
        val deleted = model(Server(null), Purpose.Place(pavillon, at(garage, a1)), listOf(bas, garage))
        assertEquals("garage", deleted.cellarID)
        deleted.load()
        assertNull(deleted.cellarID)
    }
}
