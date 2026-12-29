package com.polyforms.vinarium.features.dashboard

import com.polyforms.vinarium.features.cellar.CaveOpening
import com.polyforms.vinarium.features.dashboard.DashboardCellar.BottleGroup
import com.polyforms.vinarium.features.dashboard.DashboardCellar.Inventory
import com.polyforms.vinarium.features.dashboard.DashboardCellar.LegendRow
import com.polyforms.vinarium.features.dashboard.DashboardCellar.LegendRow.Slot
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.parseDate
import java.time.DayOfWeek
import java.time.LocalDate
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** How the home reads a cellar and its moves (`DashboardLegendTests.swift`, `MovementPeriodTests.swift`). */
class DashboardTest {
    private fun legend(vararg bottles: Pair<BottleGroup, Int>, kinds: Map<BeverageSubtype, Int> = emptyMap()) = Inventory(bottles = mapOf(*bottles), kinds = kinds).legend
    private fun row(group: BottleGroup, count: Int) = LegendRow(Slot.Group(group), count = count)

    @Test
    fun `a wine cellar keeps its families`() = assertEquals(
        listOf(row(BottleGroup.RED, 3), row(BottleGroup.WHITE, 0), row(BottleGroup.ROSE, 0), row(BottleGroup.SPARKLING, 0), row(BottleGroup.SPIRITS, 4)),
        legend(BottleGroup.RED to 3, BottleGroup.SPIRITS to 4, kinds = mapOf(BeverageSubtype.WHISKY to 4)),
    )

    @Test
    fun `spirits alone split by kind, most first`() = assertEquals(
        listOf(
            LegendRow(Slot.Kind(BottleGroup.SPIRITS, 0), BeverageSubtype.WHISKY, 2), LegendRow(Slot.Kind(BottleGroup.SPIRITS, 1), BeverageSubtype.RUM, 1),
            LegendRow(Slot.Kind(BottleGroup.SPIRITS, 2), BeverageSubtype.GIN, 1), LegendRow(Slot.OtherKinds(BottleGroup.SPIRITS), count = 1),
        ),
        legend(BottleGroup.SPIRITS to 5, kinds = mapOf(BeverageSubtype.RUM to 1, BeverageSubtype.GIN to 1, BeverageSubtype.WHISKY to 2)),
    )

    @Test
    fun `the first kind takes its group's arc`() {
        assertEquals(Slot.Group(BottleGroup.SPIRITS), Slot.Kind(BottleGroup.SPIRITS, 0).arc)
        assertEquals(Slot.ring.size, Slot.ring.toSet().size)
    }

    @Test
    fun `beers split only without spirits, and an unknown kind leaves the group whole`() {
        val kinds = mapOf(BeverageSubtype.WHISKY to 4, BeverageSubtype.IPA to 2)
        assertEquals(listOf(row(BottleGroup.SPIRITS, 4)), legend(BottleGroup.SPIRITS to 4))
        assertEquals(listOf(LegendRow(Slot.Kind(BottleGroup.BEERS, 0), BeverageSubtype.IPA, 2)), legend(BottleGroup.BEERS to 2, kinds = kinds))
        assertEquals(listOf(Slot.Kind(BottleGroup.SPIRITS, 0), Slot.Group(BottleGroup.BEERS)), legend(BottleGroup.SPIRITS to 4, BottleGroup.BEERS to 2, kinds = kinds).map { it.slot })
    }

    @Test
    fun `never more than five rows, and every bottle counted`() {
        val kinds = mapOf(
            BeverageSubtype.WHISKY to 5, BeverageSubtype.RUM to 3, BeverageSubtype.GIN to 2, BeverageSubtype.COGNAC to 1, BeverageSubtype.VODKA to 1, BeverageSubtype.ARMAGNAC to 1, BeverageSubtype.LIQUEUR to 1,
        )
        for (others in listOf(emptyMap(), mapOf(BottleGroup.BEERS to 1), mapOf(BottleGroup.BEERS to 1, BottleGroup.OTHERS to 1))) {
            val inventory = Inventory(bottles = others + (BottleGroup.SPIRITS to 14), kinds = kinds)
            assertEquals(5, inventory.legend.size)
            assertEquals(inventory.bottleCount, inventory.legend.sumOf { it.count })
            assertTrue(inventory.legend.all { it.slot.arc in Slot.ring })
        }
    }

    private fun period(day: String, today: String) = MovementPeriod.of(LocalDate.parse(day), LocalDate.parse(today), DayOfWeek.MONDAY)

    @Test
    fun `the last two days stand apart`() {
        assertEquals(MovementPeriod.Today, period("2026-12-24", "2026-12-24"))
        assertEquals(MovementPeriod.Today, period("2026-12-25", "2026-12-24"))
        assertEquals(MovementPeriod.Yesterday, period("2026-12-20", "2026-12-21"))
    }

    @Test
    fun `weeks are the calendar's, across the new year too`() {
        assertEquals(MovementPeriod.ThisWeek, period("2026-12-21", "2026-12-24"))
        assertEquals(MovementPeriod.LastWeek, period("2026-12-20", "2026-12-24"))
        assertEquals(MovementPeriod.LastWeek, period("2026-12-14", "2026-12-24"))
        assertEquals(MovementPeriod.Weeks(2), period("2026-12-13", "2026-12-24"))
        assertEquals(MovementPeriod.Weeks(3), period("2026-11-30", "2026-12-24"))
        assertEquals(MovementPeriod.LastWeek, period("2026-12-17", "2026-12-21"))
        assertEquals(MovementPeriod.ThisWeek, period("2026-12-29", "2027-01-01"))
        assertEquals(MovementPeriod.LastWeek, period("2026-12-22", "2027-01-01"))
    }

    @Test
    fun `older moves count months, then years`() {
        val expected = mapOf(
            "2026-11-29" to MovementPeriod.Months(1), "2026-10-25" to MovementPeriod.Months(1), "2026-10-24" to MovementPeriod.Months(2), "2025-12-25" to MovementPeriod.Months(11),
            "2025-12-24" to MovementPeriod.Years(1), "2023-12-24" to MovementPeriod.Years(3),
        )
        for ((day, period) in expected) assertEquals(day, period, period(day, "2026-12-24"))
    }

    @Test
    fun `only the first move of a period opens it`() {
        val events = listOf("2026-12-24", "2026-12-24", "2026-12-23", "2026-12-15", "2026-12-14").map {
            HistoryEvent(true, parseDate(it)!!, "a", "Les Charmes", BeverageType.WINE, place = BottlePlace.Slot("A1"))
        }
        assertEquals(
            listOf(MovementPeriod.Today, null, MovementPeriod.Yesterday, MovementPeriod.LastWeek, null), MovementPeriod.openings(events, LocalDate.parse("2026-12-24"), DayOfWeek.MONDAY),
        )
    }

    @Test
    fun `a favourite marked moves the heart, the figure and the shelf`() {
        val home = DashboardData(favoriteCount = 1, featured = listOf(DashboardWine("a", "Pavillon Rouge"), DashboardWine("b", "Latour", isFavorite = true)), favorites = listOf(DashboardWine("b", "Latour", isFavorite = true)))
        val added = home.marking("a", true)
        assertEquals(2, added.favoriteCount)
        assertEquals(listOf("a", "b"), added.favorites.map { it.id })
        assertTrue(added.featured.all { it.isFavorite })
        assertEquals(added, added.marking("a", true))
        assertEquals(home.copy(featured = home.featured), added.marking("a", false))
    }

    @Test
    fun `a slot reads as a row and a column`() {
        assertEquals(1 to 3, DashboardWine("a", "A", position = "B4").slot)
        assertNull(DashboardWine("a", "A", position = "AB4").slot)
        assertNull(DashboardWine("a", "A").slot)
    }

    @Test
    fun `the first answer replaces the snapshot, a failure keeps it`() = runBlocking {
        var answer: DashboardData? = DashboardData(bottleCount = 3)
        val model = DashboardModel { answer ?: throw IllegalStateException() }
        model.load()
        assertEquals(3, model.data?.bottleCount)
        answer = null
        model.load()
        assertEquals(3, model.data?.bottleCount)
        assertTrue(model.loadFailed)
    }

    @Test
    fun `the home tile checks the free slots only beside a bottle`() {
        fun opening(occupied: Int, capacity: Int, isOpen: Boolean = false): CaveOpening {
            val inventory = Inventory(capacity = capacity, occupied = occupied)
            return DashboardCellar.caveOpening(DashboardCellar("a", null, isOpen, inventory), inventory)
        }
        assertEquals(CaveOpening("a", freeOnly = true), opening(5, 12))
        assertEquals(CaveOpening("a"), opening(12, 12))
        assertEquals(CaveOpening("a"), opening(0, 12))
        assertEquals(CaveOpening("a"), opening(0, 0, isOpen = true))
        assertEquals(CaveOpening(freeOnly = true), DashboardCellar.caveOpening(null, Inventory(capacity = 12, occupied = 5)))
    }
}
