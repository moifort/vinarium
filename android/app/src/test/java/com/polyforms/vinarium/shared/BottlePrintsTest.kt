package com.polyforms.vinarium.shared

import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.features.cellar.components.organisms.CaveFraming
import com.polyforms.vinarium.features.cellar.components.organisms.CavePicture
import com.polyforms.vinarium.shared.bottle.BottleOrder
import com.polyforms.vinarium.shared.bottle.BottlePrints
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelText
import com.polyforms.vinarium.shared.bottle.LabelTraits
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class BottlePrintsTest {
    private val traits = LabelTraits(0xF3EAD6, 0x3A2C1C, typeface = LabelTraits.Typeface.DIDONE, bottleShape = LabelTraits.Silhouette.PROVENCE)

    private fun order(vintage: Int = 2015, traits: LabelTraits? = this.traits, height: Float = 204f) = BottleOrder.of(
        BottleStyle.of("wine-1", BeverageType.WINE, null, WineColor.RED, LabelFamily.CHATEAU, traits, vintage, 2026),
        LabelText("Château Margaux", "Pavillon Rouge", vintage, "Margaux", null, null), legible = true, height, 2.625f,
    )

    @Test
    fun `the same bottle finds its picture again at the next launch`() {
        assertEquals(BottlePrints.name(order()), BottlePrints.name(order()))
        // An object printed by its address would change its name at every launch.
        for (order in listOf(order(), order(traits = null))) assertFalse(order.toString(), Regex("@[0-9a-f]{4,}").containsMatchIn(order.toString()))
    }

    @Test
    fun `a change of the wine, of its label or of its size asks for another picture`() {
        val names = listOf(order(), order(vintage = 2016), order(traits = traits.copy(ink = 0)), order(traits = null), order(height = 120f)).map(BottlePrints::name)
        assertEquals(names.size, names.toSet().size)
    }

    @Test
    fun `a card of the cave has a picture of its own, for each framing and size`() {
        fun card(width: Int = 166, framing: CaveFraming = CaveFraming.CARD) = CavePicture(order(), DpSize(width.dp, 110.dp), framing, 2.625f)
        assertEquals(BottlePrints.name(card()), BottlePrints.name(card()))
        val names = listOf(order(), card(), card(width = 56), card(framing = CaveFraming.THUMBNAIL)).map(BottlePrints::name)
        assertEquals(names.size, names.toSet().size)
    }
}
