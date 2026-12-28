package com.polyforms.vinarium.features.onboarding

import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class OnboardingModelsTest {
    @Test
    fun `every cooler's grid holds its bottles within the limits`() {
        for (preset in cellarPresets) {
            val (rows, cols) = preset.defaultGrid()
            assertTrue("${preset.id}: $rows x $cols", rows * cols >= preset.bottles)
            assertTrue(rows in 1..OnboardingLimits.MAX_ROWS && cols in 1..OnboardingLimits.MAX_COLS)
            assertTrue(preset.zones in 1..OnboardingLimits.MAX_ZONES)
        }
        assertEquals(cellarPresets.size, cellarPresets.map { it.id }.toSet().size)
    }

    @Test
    fun `a grid is the one iOS draws`() {
        assertEquals(CellarGrid(6, 7), CellarPreset.gridFor(38))
        assertEquals(CellarGrid(1, 1), CellarPreset.gridFor(0))
        assertEquals(CellarGrid(26, 100), CellarPreset.gridFor(5000))
    }

    @Test
    fun `a search ignores accents and case, and keeps the letters in order`() {
        val found = presetSections(cellarPresets, " la sommeliere ").flatMap { it.models }
        assertEquals(setOf("La Sommelière"), found.map { it.brand }.toSet())
        assertEquals(emptyList<PresetSection>(), presetSections(cellarPresets, "introuvable"))
        val letters = presetSections(cellarPresets + CellarPreset("x", "3Cave", "Une", 10, 1), "").map { it.letter }
        assertEquals("#", letters.last())
        assertEquals(letters.dropLast(1).sorted(), letters.dropLast(1))
    }

    private class Server(var fails: Boolean = false) : OnboardingClient {
        val saved = mutableListOf<List<Any>>()
        override suspend fun launch() = error("unused")
        override suspend fun complete(firstName: String, rows: Int, cols: Int, zones: Int) {
            if (fails) error("panne")
            saved += listOf(firstName, rows, cols, zones)
        }
    }

    @Test
    fun `the setup saves the trimmed name and the cooler's size`() = runTest {
        val server = Server()
        val model = OnboardingViewModel(server)
        assertFalse(model.submit())
        model.firstName = " Camille "
        model.select(PresetChoice.Preset(CellarPreset("x", "Marque", "Une", 38, 2)))
        assertTrue(model.submit())
        assertEquals(listOf(listOf<Any>("Camille", 6, 7, 2)), server.saved)
    }

    @Test
    fun `a refused setup says why and can be sent again`() = runTest {
        val server = Server(fails = true)
        val model = OnboardingViewModel(server).apply { firstName = "Camille" }
        assertFalse(model.submit())
        assertEquals("panne", model.error)
        assertFalse(model.isSubmitting)
        server.fails = false
        assertTrue(model.submit())
        assertEquals(null, model.error)
        // Saved: a second tap, before the screen leaves, sends nothing.
        assertFalse(model.submit())
        assertEquals(1, server.saved.size)
    }
}
