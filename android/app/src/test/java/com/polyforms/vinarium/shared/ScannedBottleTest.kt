package com.polyforms.vinarium.shared

import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelText
import com.polyforms.vinarium.shared.bottle.LabelTraits
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ScannedBottleTest {
    @Test
    fun `a wine always wears the same bottle`() {
        fun style() = BottleStyle.of("wine-1", BeverageType.WINE, null, WineColor.RED, LabelFamily.CHATEAU, vintage = 2015, year = 2026)
        assertEquals(style(), style())
    }

    @Test
    fun `a colour is read as the API writes it`() {
        assertEquals(0xD4AF37, LabelTraits.hex("#d4af37"))
        assertNull(LabelTraits.hex("d4af37"))
        assertEquals("#0a0b0c", LabelTraits.hexString(0x0A0B0C))
    }

    @Test
    fun `a name too long leaves the classification and the appellation to their own lines`() {
        val text = LabelText("Château La Tour Blanche", "Château La Tour Blanche 1er Cru Classé en 1855 Sauternes", 2022, "Sauternes", "1er Cru Classé", null)
        assertEquals("Château La Tour Blanche", text.titles.last())
    }
}
