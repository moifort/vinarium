package com.polyforms.vinarium.shared

import java.util.Locale
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test

class MoneyTest {
    private val phone = Locale.getDefault()

    @Before fun french() = Locale.setDefault(Locale.FRANCE)
    @After fun restore() = Locale.setDefault(phone)

    @Test
    fun `an amount is glued to its symbol and shortened in thousands`() {
        assertEquals("18€", Money.glued(18.4))
        assertEquals("999€", Money.short(999.0))
        assertEquals("3,5k€", Money.short(3_500.0))
        assertEquals("120k€", Money.short(120_000.0))
    }

    @Test
    fun `the currency is the region's, euros when it has no rate`() {
        Locale.setDefault(Locale.US)
        assertEquals("$108", Money.formatted(100.0, 0))
        assertEquals("$3.8k", Money.short(3_500.0))
        Locale.setDefault(Locale.Builder().setLanguage("pt").setRegion("BR").build())
        assertEquals("€", Money.symbol)
    }

    @Test
    fun `a typed price keeps its cents, comma or dot`() {
        assertEquals(12.5, Money.number("12,5")!!, 0.0)
        assertNull(Money.number(" "))
        assertEquals("12.5", Money.decimalText(12.5))
        assertEquals("350", Money.decimalText(350.0))
        assertEquals("12.05", Money.decimalText(12.05))
    }
}
