package com.polyforms.vinarium.shared

import org.junit.Assert.assertEquals
import org.junit.Test
import java.util.Locale

class LocalizationTest {
    private val table = Strings.parse(
        """{"%lld vins": {"en": {"one": "%lld wine", "other": "%lld wines"}},
            "De %@ à %@": {"ja": "%2${'$'}@ / %1${'$'}@"},
            "Cave": {"en": "Cellar"}}""",
    )

    private fun render(key: String, language: String, vararg args: Any?) =
        Strings.render(table[key], key, language, Locale.ENGLISH, args) { if (it == 1L) "one" else "other" }

    @Test
    fun `an unserved phone language falls back to English`() {
        assertEquals("en", Strings.languageFor(Locale.forLanguageTag("pl-PL")))
        assertEquals("pt", Strings.languageFor(Locale.forLanguageTag("pt-BR")))
    }

    @Test
    fun `a missing translation reads the French key`() {
        assertEquals("Cellar", render("Cave", "en"))
        assertEquals("Cave", render("Cave", "de"))
        assertEquals("Inconnu", render("Inconnu", "en"))
    }

    @Test
    fun `a count picks its plural form and groups thousands`() {
        assertEquals("1 wine", render("%lld vins", "en", 1))
        assertEquals("1,240 wines", render("%lld vins", "en", 1240))
    }

    @Test
    fun `positions are kept`() = assertEquals("2030 / 2026", render("De %@ à %@", "ja", "2026", "2030"))
}
