package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.features.dashboard.HistoryEvent
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.WineColor
import java.time.Instant
import java.time.ZoneId
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** How the journal gathers movements and reads its pages (`JournalTests.swift`). */
class JournalTest {
    private val utc = ZoneId.of("UTC")

    private fun movement(
        id: String, actor: String = "alice", name: String = "Les Charmes", producer: String = "Domaine", vintage: Int = 2020, type: BeverageType = BeverageType.WINE,
        place: BottlePlace = BottlePlace.Slot("A1"), entered: Boolean = false, seconds: Long = 43_200, cellarID: String? = "bas", cellarName: String? = "Cave du bas",
    ) = JournalMovement(HistoryEvent(entered, Instant.ofEpochSecond(seconds), id, name, type, null, WineColor.WHITE, vintage, place, null, producer), actor, cellarID, cellarName)

    private fun page(vararg events: JournalMovement, next: String? = null) = HistoryPage(events.toList(), next != null, next)
    private fun rows(vararg events: JournalMovement, zone: ZoneId = utc) = JournalDay.group(events.toList(), zone).flatMap { it.rows }

    @Test
    fun `bottles of one wine taken out together share a line and keep their slots`() {
        val rows = rows(
            movement("a", name = " LÉS  Charmes", producer = "DOMAINE", place = BottlePlace.Slot("C3")), movement("b", place = BottlePlace.Slot("C4"), seconds = 42_000),
            movement("c", entered = true), movement("d", entered = true),
        )
        assertEquals(listOf(listOf("a", "b"), listOf("c"), listOf("d")), rows.map { row -> row.bottles.map { it.wineID } })
        assertEquals(listOf(BottlePlace.Slot("C3"), BottlePlace.Slot("C4")), rows[0].slots)
    }

    @Test
    fun `exits only join in the same cellar, the same day, by the same person`() {
        val days = JournalDay.group(
            listOf(
                movement("late", seconds = 83_000), movement("a"), movement("b", actor = "bob"), movement("c", producer = "Another"), movement("d", name = "Charmes"),
                movement("e", vintage = 2019), movement("f", type = BeverageType.SPIRIT), movement("g", place = BottlePlace.Cellar("Placard"), cellarID = "p", cellarName = "Placard"),
                movement("h", place = BottlePlace.Cellar("Cuisine"), cellarID = "k", cellarName = "Cuisine"), movement("i", place = BottlePlace.Cellar("Placard"), cellarID = "p", cellarName = "Placard"),
            ),
            ZoneId.of("+01:00"),
        )
        assertEquals(listOf(1, 8), days.map { it.rows.size })
        assertEquals(2, days[1].rows.first { it.cellar == "Placard" }.bottles.size)
    }

    @Test
    fun `an unknown cellar is never named, an unnamed one keeps its default`() {
        val unknown = rows(movement("a", cellarID = null, cellarName = null), movement("b", place = BottlePlace.Slot("C4"), cellarID = null, cellarName = null))
        assertEquals(listOf(null, null), unknown.map { it.cellar })
        val primary = CellarSummary("one", null, isPrimary = true).displayName
        assertEquals(primary, rows(movement("a", cellarID = "one", cellarName = null))[0].cellar)
        assertEquals(primary, rows(movement("a", place = BottlePlace.journal("", hasSlot = false, null), cellarID = "one", cellarName = null))[0].cellar)
    }

    @Test
    fun `a rename keeps a cellar, a shared name does not merge two`() {
        val rows = rows(movement("a", cellarID = "one", cellarName = "Garage"), movement("b", cellarID = "two", cellarName = "Garage"), movement("c", cellarID = "one", cellarName = "Réserve"))
        assertEquals(listOf(listOf("a", "c"), listOf("b")), rows.map { row -> row.bottles.map { it.wineID } })
    }

    @Test
    fun `a day split over pages shows once whole`() = runBlocking {
        val model = JournalViewModel { _, cursor ->
            when (cursor) {
                null -> page(next = "empty")
                "empty" -> page(movement("a"), next = "partial")
                else -> page(movement("b"), movement("entry", entered = true))
            }
        }
        model.reload()
        assertTrue(model.isLoaded)
        model.more()
        assertTrue(model.days.isEmpty())
        model.more()
        assertEquals(2, model.visibleDays(JournalFilter.EXITS)[0].rows[0].bottles.size)
        assertEquals(1, model.visibleDays(JournalFilter.ENTRIES)[0].rows.size)
        assertNull(model.cursor)
    }

    @Test
    fun `a page that fails keeps the days read and is asked again`() = runBlocking {
        var fails = true
        val model = JournalViewModel { _, cursor ->
            if (cursor == null) page(movement("a", seconds = 140_000), movement("b"), next = "b")
            else if (fails) error("offline").also { } else page(movement("c", entered = true))
        }
        model.reload()
        model.more()
        assertTrue(model.hasFailed && !model.isLoading)
        assertEquals(1, model.days.size)
        fails = false
        model.retry()
        assertFalse(model.hasFailed)
        assertEquals("c", model.visibleDays(JournalFilter.ENTRIES)[0].rows[0].wine.wineID)
    }

    @Test
    fun `a cursor deleted meanwhile starts over instead of showing bottles twice`() = runBlocking {
        val asked = mutableListOf<String?>()
        val model = JournalViewModel { _, cursor ->
            asked += cursor
            if (asked.size == 3) page(movement("a")) else page(movement("a"), next = if (asked.size == 1) "before" else "after")
        }
        model.reload()
        model.more()
        assertTrue(model.hasFailed)
        model.retry()
        assertNull(asked[2])
        assertEquals(1, model.days[0].rows[0].bottles.size)
    }
}
