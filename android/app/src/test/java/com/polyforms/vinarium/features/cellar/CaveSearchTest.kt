package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.features.cellar.CaveSearchTag.Drink
import com.polyforms.vinarium.features.cellar.CaveSearchTag.Place
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.features.ProjectArtwork
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** What the cave's search finds and offers, on two racks and a cupboard of spirits (`CaveSearchTests.swift`). */
class CaveSearchTest {
    init {
        ProjectArtwork.install()
    }

    private val racks = CellarSummary("racks", "Cuisine", isPrimary = true, rows = 3, cols = 3, placedCount = 5)
    private val garage = CellarSummary("garage", "Garage", isPrimary = false, rows = 1, cols = 3, placedCount = 1)
    private val year = 2026
    private val ready = CaveSearchTag.Moment(MomentKind.READY)
    private val soon = CaveSearchTag.Moment(MomentKind.SOON)
    private val keep = CaveSearchTag.Moment(MomentKind.KEEP)
    private val red = Drink(DrinkKind.RED)
    private val white = Drink(DrinkKind.WHITE)

    private fun card(id: String, color: WineColor, from: Int?, until: Int?, vararg slots: Triple<String, Int, Int>, subtype: BeverageSubtype? = null) = CaveCard.of(
        CellarCuvee(
            id, Wine(id, id.replaceFirstChar(Char::uppercase), color = color, subtype = subtype, domain = "Château $id", drinkFrom = from, drinkUntil = until, isInCellar = true),
            slots.map { (cellar, row, col) -> CuveeSlot("$id-$row-$col", cellar, row, col, rowLetter(row), col + 1) },
        ),
        year,
    )

    private val cards = listOf(
        card("margaux", WineColor.RED, 2020, 2035, Triple("racks", 0, 0), Triple("racks", 1, 0)),
        card("bandol", WineColor.RED, 2030, 2040, Triple("racks", 0, 1)),
        card("chablis", WineColor.WHITE, 2022, 2027, Triple("racks", 1, 1), Triple("garage", 0, 0)),
        card("krug", WineColor.WHITE, null, null, Triple("racks", 1, 2), subtype = BeverageSubtype.SPARKLING),
    )
    private val spirits = CellarFixtures.spirits.map { CaveCard.of(it, year) }

    private fun rails(tags: List<CaveSearchTag> = emptyList(), text: String = "", cellar: String? = "racks") = CaveRails.of(
        (cards + spirits).mapNotNull { card -> card.copy(slots = card.slots.filter { cellar == null || it.cellarID == cellar }).takeIf { it.slots.isNotEmpty() } },
        listOf(racks, garage, CellarFixtures.cupboard), cellar, freeOnly = false, knowsFreeSlots = true, CaveSearch(tags, text), year,
    )

    /** "Margaux racks A1 B1": the wine, then each cellar with its slots; a free slot is "+". */
    private fun found(vararg tags: CaveSearchTag, text: String = "", cellar: String? = "racks"): List<String> {
        val rails = rails(tags.toList(), text, cellar)
        assertTrue(rails.rows.isEmpty() && rails.kinds.isEmpty() && rails.cellars.isEmpty() && rails.cases == null)
        return rails.results.orEmpty().map { found ->
            val name = (found.content as? CaveRails.Content.Bottle)?.card?.title ?: "+"
            (listOf(name) + found.lines.flatMap { listOf(it.stock.id) + it.stock.positions }).joinToString(" ")
        }
    }

    @Test
    fun `a card shows the price of the bottle it opens`() {
        val slots = listOf(Triple("racks", 0, 250.0), Triple("racks", 1, 310.0), Triple("garage", 0, null)).mapIndexed { index, (cellar, row, price) ->
            CuveeSlot("b$index", cellar, row, 0, rowLetter(row), 1, price = price)
        }
        val margaux = CaveCard.of(CellarCuvee("margaux", Wine("b0", "Margaux", purchasePrice = 250.0), slots), year)
        fun opened(text: String) = CaveRails.of(listOf(margaux), listOf(racks, garage), null, false, false, CaveSearch(text = text), year).results.orEmpty().map {
            val bottle = it.content as CaveRails.Content.Bottle
            "${bottle.bottleID} ${bottle.card.price}"
        }
        assertEquals(listOf("b0 ${Money.formatted(250.0, 0)}"), opened("margaux"))
        assertEquals(listOf("b1 ${Money.formatted(310.0, 0)}"), opened("b1"))
        // The bottle found in the garage has no price: none is borrowed from the others.
        assertEquals(listOf("b2 null"), opened("garage"))
    }

    @Test
    fun `tags of one family add up and families narrow each other`() {
        assertEquals(listOf("Margaux racks A1 B1", "Bandol racks A2"), found(red))
        assertEquals(listOf("Margaux racks A1 B1", "Bandol racks A2", "Chablis racks B2"), found(red, white))
        assertEquals(listOf("Margaux racks A1 B1"), found(red, ready))
        assertEquals(listOf("Margaux racks B1"), found(red, ready, Place("B")))
        // A sparkling wine is not among the whites.
        assertEquals(listOf("Chablis racks B2"), found(white))
        assertEquals(listOf("Krug racks B3"), found(Drink(DrinkKind.SPARKLING)))
    }

    @Test
    fun `moments follow the home's rules`() {
        assertEquals(listOf("Chablis racks B2"), found(soon))
        assertEquals(listOf("Bandol racks A2"), found(keep))
        assertFalse(MomentKind.READY.holds(null, null, 2026))
        assertTrue(MomentKind.READY.holds(2026, null, 2026))
        assertFalse(MomentKind.READY.holds(2020, 2025, 2026))
        assertTrue(MomentKind.SOON.holds(null, 2027, 2026))
        assertFalse(MomentKind.SOON.holds(null, 2028, 2026))
    }

    @Test
    fun `text finds the wine, its kind and its cellar`() {
        assertEquals(listOf("Margaux racks A1 B1"), found(text = "chateau MARG"))
        assertEquals(listOf("Krug racks B3"), found(text = "champ"))
        assertEquals(emptyList<String>(), found(white, text = "krug"))
        assertEquals(listOf("Chablis garage A1"), found(text = "garage", cellar = null))
        assertEquals(listOf("Margaux racks A1 B1", "Bandol racks A2"), found(text = "rosso"))
        assertEquals(emptyList<String>(), found(text = "ross"))
    }

    @Test
    fun `a slot is read however it is typed`() {
        for (text in listOf("a2", "A02", "A 02", "a-2")) assertEquals(text, listOf("Bandol racks A2"), found(text = text))
        assertEquals(listOf("Margaux racks A1", "Bandol racks A2"), found(text = "a0"))
        // A letter alone may still begin a name: nothing is hidden yet.
        assertEquals(3, rails(text = "a").rows.size)
        assertEquals(emptyList<String>(), found(text = "z2"))
    }

    @Test
    fun `a free slot shows only when it is all that is asked`() {
        assertEquals(listOf("+ racks A3"), found(Place("A", 3)))
        assertEquals(listOf("+ racks A3", "+ garage A3"), found(Place("A", 3), cellar = null))
        assertEquals(emptyList<String>(), found(Place("A", 3), red))
        assertEquals(listOf("Margaux racks A1", "Bandol racks A2"), found(Place("A")))
        assertEquals(emptyList<String>(), found(Place("A", 9)))
    }

    @Test
    fun `a cellar without slots answers to kinds, not to places`() {
        assertEquals(3, rails(listOf(Drink(DrinkKind.WHISKY)), cellar = "placard").results?.size)
        assertEquals(spirits.size, rails(listOf(Drink(DrinkKind.SPIRIT)), cellar = "placard").results?.size)
        assertTrue(rails(listOf(Place("A")), cellar = "placard").isEmpty)
        // There, "a1" is a word like any other.
        assertTrue(rails(text = "a1", cellar = "placard").isEmpty)
        assertEquals(listOf("Chablis racks B2 garage A1", "Lagavulin 16 ans placard"), found(Drink(DrinkKind.WHISKY), white, cellar = null).take(2))
    }

    @Test
    fun `a wine shows every cellar of its own on one card`() {
        val found = CaveRails.of(CellarFixtures.wines.map { CaveCard.of(it, year) }, CellarFixtures.cellars, null, false, true, CaveSearch(text = "pavillon"), year).results!!
        val lines = found.single().lines
        assertEquals(listOf("bas", "garage", "large", "reserve"), lines.map { it.stock.id })
        assertEquals(listOf("C08–10", "M63–64", "X92"), lines[3].stock.positions)
        // Only the cellars drawn in zones unfold.
        assertEquals(listOf(false, false, true, true), lines.map { it.reserve != null })
        assertEquals(listOf(3, 2, 1), lines[3].reserve?.runs?.map { it.size })
    }

    @Test
    fun `an unfolded card takes a line of its own and leaves no hole`() {
        val results = CaveRails.of(
            CellarFixtures.wines.take(5).map { CaveCard.of(it, year) }, CellarFixtures.cellars, "reserve", false, true,
            CaveSearch(listOf(red, white, Drink(DrinkKind.ROSE), Drink(DrinkKind.SPARKLING))), year,
        ).results!!
        fun layout(index: Int?) = CaveRails.foundRows(results, index?.let { CaveRails.Unfolded(results[it].id, "reserve") }).map { if (it.reserve == null) it.cards.size else 0 }
        assertEquals(5, results.size)
        assertEquals(listOf(2, 2, 1), layout(null))
        assertEquals(listOf(0, 2, 2), layout(0))
        assertEquals(listOf(2, 0, 2), layout(1))
        assertEquals(listOf(2, 2, 0), layout(4))
        assertEquals(listOf(2, 2, 0), layout(3))
    }

    @Test
    fun `a slot narrows its row and a row widens its slots`() {
        val search = CaveSearch(listOf(Place("A"), red), "a2").placed(3)!!
        assertEquals(CaveSearch(listOf(red, Place("A", 2))), search)
        assertEquals(listOf(red, Place("A")), search.adding(Place("A", 3)).adding(Place("A")).tags)
        for (text in listOf("rouge", "a", "a0", "z2")) assertNull(text, CaveSearch(text = text).placed(3))
    }

    @Test
    fun `replacing a tag keeps its place and no double`() {
        val search = CaveSearch(listOf(red, white, ready)).replacing(ready, keep)
        assertEquals(listOf(red, white, keep), search.tags)
        assertEquals(listOf(white, keep), search.replacing(red, white).tags)
    }

    @Test
    fun `only tags that find something are offered`() {
        assertEquals(listOf(listOf(red, white, Drink(DrinkKind.SPARKLING)), listOf(ready, soon, keep), listOf(Place("A"), Place("B"))), rails().offer.lines)
        // Every red to keep is on row A: neither "Rouge" nor "A" would narrow it further.
        assertEquals(listOf(listOf(ready, soon)), rails(listOf(keep)).offer.lines)
        assertFalse(rails(cellar = null).offer.lines.flatten().any { it is Place })
        assertFalse(rails(cellar = "placard").offer.lines.flatten().any { it !is Drink })
        assertTrue(Drink(DrinkKind.SPIRIT) in rails(cellar = "placard").offer.lines[0])
    }

    @Test
    fun `typing offers the tag meant`() {
        assertEquals(listOf(listOf(red)), rails(text = "rou").offer.lines)
        assertEquals(listOf(listOf(ready, soon)), rails(text = "boi").offer.lines)
        assertEquals(emptyList<Any>(), rails(text = "r").offer.lines)
        assertEquals(listOf(listOf(Place("A"), Place("A", 1), Place("A", 2))), rails(text = "a").offer.lines)
        assertEquals(listOf(listOf(Place("B", 2))), rails(listOf(white), "b0").offer.lines)
    }

    @Test
    fun `a tag's menu holds what it can become`() {
        val offer = rails(listOf(red, Place("A"))).offer
        // Row A has no white.
        assertEquals(listOf(red), offer.alternatives[red])
        assertEquals(listOf(Place("A"), Place("B")), offer.alternatives[Place("A")])
    }
}
