package com.polyforms.vinarium.features.wines

import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.vineyard.VineyardAtlas
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WinesTest {
    private val atlas = VineyardAtlas.of(File("../../ios/Vinarium/Resources/Landscapes/landscapes.json").readText())
    private var next = 0

    private fun wine(name: String, type: BeverageType = BeverageType.WINE, region: String? = null, country: String? = null, rating: Int? = null, consumed: LocalDate? = null, subtype: BeverageSubtype? = null) =
        Wine(
            "w${next++}", name, type, if (type == BeverageType.WINE) WineColor.RED else null, subtype, region = region, country = country, rating = rating,
            consumedDate = consumed?.atTime(20, 0)?.atZone(ZoneId.systemDefault())?.toInstant(),
        )

    @Test
    fun `the same wine drunk three times is one drink and three tastings`() {
        val tasted = List(3) { wine("Margaux", country = "France", rating = 4) }
        val showcase = WinesShowcase.of(tasted = tasted, inCellar = listOf(wine("MARGAUX", country = "Frankreich")), atlas = atlas)
        assertEquals(WinesShowcase.Figures(1, 3, 1, 0), showcase.figures)
        assertEquals(listOf(WinesShowcase.RatingLevel(4, 1)), showcase.ratings)
    }

    @Test
    fun `a drink only recommended counts nowhere else`() {
        val showcase = WinesShowcase.of(recommended = listOf(wine("Hermitage").copy(recommendedBy = " ")), atlas = atlas)
        assertEquals(0, showcase.figures.drinks)
        assertEquals(null, showcase.recommended.single().person)
    }

    @Test
    fun `the countries too few are gathered abroad, after the regions`() {
        val wines = List(2) { wine("B$it", region = "Bourgogne", country = "France") } + List(5) { wine("I$it", region = "Toscana", country = "Italie") } + wine("R", country = "Espagne")
        val cards = WinesShowcase.of(inCellar = wines, atlas = atlas).sections.single().cards
        assertTrue(cards[0] is WinesShowcase.Card.Country)
        assertEquals(WinesShowcase.Card.Region("Bourgogne"), cards[1])
        assertTrue(cards[2] is WinesShowcase.Card.Abroad)
    }

    @Test
    fun `a second drink has its section from ten, its unknown styles last`() {
        fun beers(count: Int) = List(count) { wine("Beer $it", BeverageType.BEER, subtype = if (it == 0) BeverageSubtype.IPA else null) }
        val wines = List(12) { wine("W$it", region = "Loire", country = "France") }
        assertEquals(1, WinesShowcase.of(inCellar = wines + beers(9), atlas = atlas).sections.size)
        val beer = WinesShowcase.of(inCellar = wines + beers(10), atlas = atlas).sections[1]
        assertEquals(listOf(BeverageSubtype.IPA, BeverageSubtype.OTHER), beer.cards.map { (it as WinesShowcase.Card.Style).subtype })
    }

    @Test
    fun `a year ago reaches a week either side, the closest day first`() {
        val today = LocalDate.of(2026, 12, 27)
        val tasted = listOf(-8L, -7L, 1L).map { wine("Day $it", consumed = LocalDate.of(2025, 12, 27).plusDays(it)) }
        assertEquals(listOf("Day 1", "Day -7"), WinesShowcase.of(tasted = tasted, today = today, atlas = atlas).yearAgo.map { it.bottle.name })
    }

    @Test
    fun `a link opens its view, sorted as it was left when that view has the sort`() {
        val left = WineListFilters(WineListMode.GIFTED, WineSort.PERSON, descending = false, color = WineColor.RED)
        assertEquals(WineListFilters(WineListMode.FAVORITES), left.opened(WineListOpening.FAVORITES))
        assertEquals(WineSort.PERSON, left.opened(WineListOpening.RECOMMENDED).sort)
        assertEquals(WineStatusFilter.CONSUMED, left.opened(WineListOpening.TASTED).status)
        assertEquals(WineSort.UPDATED_AT, left.turned(WineListMode.ALL).sort)
    }

    @Test
    fun `the list groups by month, by price and by person`() {
        Locale.setDefault(Locale.FRANCE)
        val wines = listOf(
            wine("A").copy(updatedAt = Instant.parse("2026-09-12T10:00:00Z"), purchasePrice = 15.0, giftedBy = "Paul"),
            wine("B").copy(updatedAt = Instant.parse("2026-10-12T10:00:00Z")),
            wine("C").copy(updatedAt = Instant.parse("2026-10-20T10:00:00Z"), purchasePrice = 200.0, giftedBy = "Anne"),
        )
        fun groups(sort: WineSort, descending: Boolean = true) = WineGroup.of(wines, WineListFilters(WineListMode.GIFTED, sort, descending)).map { group -> group.wines.map { it.name } }
        assertEquals(listOf("Octobre 2026", "Septembre 2026"), WineGroup.of(wines, WineListFilters()).map { it.label })
        assertEquals(listOf(listOf("C", "B"), listOf("A")), groups(WineSort.UPDATED_AT))
        assertEquals(listOf(listOf("A"), listOf("C"), listOf("B")), groups(WineSort.PRICE, descending = false))
        assertEquals(listOf(listOf("C"), listOf("A"), listOf("B")), groups(WineSort.PERSON, descending = false))
        assertEquals(listOf(listOf("A"), listOf("C"), listOf("B")), groups(WineSort.PERSON))
    }

    @Test
    fun `a name is found by the start of its words, accents aside`() {
        assertTrue(matchesName("Jean-Clément Roy", "cle"))
        assertTrue(matchesName("Jean-Clément Roy", "ro jea"))
        assertFalse(matchesName("Jean-Clément Roy", "lem"))
    }

    @Test
    fun `whoever already played the part comes first`() {
        val people = listOf(KnownPerson("Zoé", tasted = 9), KnownPerson("Paul", gave = 1), KnownPerson("Anne", gave = 3))
        assertEquals(listOf("Zoé", "Anne", "Paul"), people.suggested(PersonRole.GIVER, listOf("Zoé")))
        assertEquals(listOf("Paul", "Anne", "Zoé"), listOf(people[0], people[1].chosen(PersonRole.GIVER, Instant.EPOCH), people[2]).suggested(PersonRole.GIVER, emptyList()))
    }
}
