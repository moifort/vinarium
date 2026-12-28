package com.polyforms.vinarium.shared

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class WineTest {
    @Test
    fun `the producer is set above a name that does not carry it`() {
        assertNull(Wine.overline("Château Margaux", "Pavillon Rouge du chateau margaux"))
        assertEquals("Krug", Wine.overline(" Krug ", "Grande Cuvée"))
        assertEquals("Château Margaux", Wine.domain("Château Margaux", "Pavillon Rouge du Château Margaux"))
        assertNull(Wine.domain("Chateau Margaux", "Château Margaux"))
    }

    @Test
    fun `a full name is abbreviated`() {
        assertEquals("Marie D.", Wine.abbreviated("Marie Dupont"))
        assertEquals("Marie", Wine.abbreviated("Marie"))
    }

    @Test
    fun `an address is shortened to its street and its city`() {
        assertEquals("38 Rue de Bellefond", PlaceLabel.short("38 Rue de Bellefond, 75009 Paris, France"))
        assertEquals("38, Rue de Bellefond", PlaceLabel.short("38, Rue de Bellefond, Paris"))
        assertEquals("Paris", PlaceLabel.city("38 Rue de Bellefond, 75009 Paris, France"))
        assertNull(PlaceLabel.city("Margaux, France"))
    }

    @Test
    fun `a cellar keeps its colour when others come and go`() {
        val first = CellarTagPalette.assign(emptyMap(), setOf("a", "b", "c"))
        assertEquals(3, first.values.toSet().size)
        val then = CellarTagPalette.assign(first, setOf("b", "c", "d"))
        assertEquals(first["b"], then["b"])
        assertEquals(4, then.values.toSet().size)
    }

    @Test
    fun `a movement names its cellar when the slot leaves it in doubt`() {
        val garage = MovementCellar("1", "Garage")
        assertTrue(garage.needsNaming(listOf("1", "2")))
        assertTrue(garage.needsNaming(listOf("2")))
        assertFalse(garage.needsNaming(listOf("1")))
        assertTrue(garage.isSame(MovementCellar("1", "Atelier")))
    }
}
