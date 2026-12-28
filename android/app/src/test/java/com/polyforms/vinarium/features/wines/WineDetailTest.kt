package com.polyforms.vinarium.features.wines

import com.polyforms.vinarium.features.cellar.CellarStock
import com.polyforms.vinarium.features.cellar.CuveeSlot
import com.polyforms.vinarium.features.wines.components.organisms.strip
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.bestPattern
import java.time.LocalDate
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class WineDetailTest {
    init {
        bestPattern = { _, skeleton -> skeleton }
    }

    private val now = WineDetailFixtures.now
    private fun story(wine: WineDetail) = WineStory(wine, WineDetailFixtures.cellarList, now).steps
    private fun day(year: Int, month: Int, day: Int) = LocalDate.of(year, month, day).atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant()

    @Test
    fun `a removal and a placement of one day read as a single move`() {
        val steps = story(WineDetailFixtures.wine())
        assertEquals(listOf("acquired", "in-0", "move-1", "today", "window"), steps.map { it.id })
        assertTrue(steps[2].slot is StoryStep.Slot.Move)
        assertEquals(StoryStep.State.Current, steps[3].state)
    }

    @Test
    fun `a bottle drunk ends on its tasting, then on its bare window`() {
        val steps = story(WineDetailFixtures.tastedWine(listOf("Jean")))
        assertEquals(listOf("acquired", "in-0", "out-1", "tasted", "window"), steps.map { it.id })
        assertEquals(StoryStep.State.Current, steps[3].state)
        assertEquals(StoryStep.State.Window(null), steps[4].state)
    }

    @Test
    fun `the strip keeps the first step and drops the latest move for the window`() {
        assertEquals(listOf("acquired", "in-0", "today", "window"), strip(story(WineDetailFixtures.wine())).map { it.id })
    }

    @Test
    fun `files follow the events of their day and precede today`() {
        val wine = WineDetailFixtures.wine()
        val ids = story(wine).withAttachments(wine.attachments).map { it.id }
        assertEquals(ids.indexOf("in-0") + 1, ids.indexOfFirst { it.startsWith("attachments") })
    }

    @Test
    fun `the window says how much of it has gone`() {
        assertEquals(StoryStep.State.Window(0.5f), WineStory.drinkingWindow(2024, 2028, now)?.state)
        assertEquals(StoryStep.State.Window(0f), WineStory.drinkingWindow(2030, 2040, now)?.state)
        assertNull(WineStory.drinkingWindow(2040, 2030, now))
        assertNull(WineStory.drinkingWindow(null, null, now))
    }

    @Test
    fun `an odd run of facts gives its first the full row`() {
        fun fact(id: String, size: WineFact.Size = WineFact.Size.HALF) = WineFact(id, id, id, size = size)
        val rows = WineFact.rows(listOf(fact("a", WineFact.Size.COMPACT), fact("b", WineFact.Size.COMPACT), fact("c"), fact("d"), fact("e"), fact("f", WineFact.Size.WIDE)))
        assertEquals(listOf(listOf("a", "b"), listOf("c"), listOf("d", "e"), listOf("f")), rows.map { row -> row.map { it.id } })
    }

    @Test
    fun `neighbours of a large cellar read as one run`() {
        fun slot(row: Int, col: Int) = CuveeSlot("$row-$col", "r", row, col, ('A' + row).toString(), col + 1, true)
        val stock = CellarStock.of("r", "Réserve", 26, 100, listOf(slot(2, 9), slot(2, 7), slot(2, 8), slot(12, 62)))
        assertEquals(4, stock.count)
        assertEquals(listOf("C08–10", "M63"), stock.positions)
    }

    @Test
    fun `under ten percent a price has not moved`() {
        assertEquals(PriceTrend.Direction.FLAT, PriceTrend.directionOf(0.09))
        assertEquals("+42%", PriceTrend.label(0.417))
        assertEquals("−16%", PriceTrend.label(-0.155))
        assertNull(PriceTrend.of(listOf(PriceTrend.Point(24.0, now))))
    }

    @Test
    fun `a field left empty is erased, and only those the form shows`() {
        val initial = WineDetailFixtures.fields
        val emptied = initial.copy(region = "", giftedBy = "", cuvee = "").change(initial).cleared
        assertTrue(emptied.containsAll(listOf(WineChange.Field.REGION, WineChange.Field.GIFTED_BY, WineChange.Field.CUVEE)))
        assertFalse(WineChange.Field.COUNTRY in emptied)
        val beer = initial.copy(beverageType = BeverageType.BEER, cuvee = "").change(initial)
        assertFalse(WineChange.Field.CUVEE in beer.cleared)
        assertNull(beer.color)
        // Nothing was there: nothing to erase.
        assertFalse(WineChange.Field.GIFTED_BY in WineEditFields("Vin").change(WineEditFields("Vin")).cleared)
    }

    @Test
    fun `a housemate is named once over their lines, the month once over its own`() {
        val lines = WineCommentThread.lines(WineDetailFixtures.thread, null)
        assertEquals(2, lines.count { it is WineCommentThread.Line.Month })
        val marie = lines.filterIsInstance<WineCommentThread.Line.Other>().filter { it.name == "Marie" }
        assertEquals(listOf(true to false, false to true), marie.map { it.showsName to it.showsAvatar })
        assertTrue(lines.last() is WineCommentThread.Line.Mine)
        assertTrue(WineCommentThread.lines(listOf(WineOpinion(isMine = true, rating = 4, saidAt = day(2026, 1, 2))), null).isEmpty())
    }

    @Test
    fun `typing narrows the known people by any word, whatever the accents`() {
        assertTrue(matchesName("Jean-Clément Roy", "cle"))
        assertFalse(matchesName("Jean-Clément Roy", "ment"))
        assertEquals(listOf("Léa Martin"), listOf("Paul Durand", "Léa Martin").narrowed("lea"))
        assertEquals(2, listOf("Paul Durand", "Léa Martin").narrowed("Paul Durand").size)
    }
}
