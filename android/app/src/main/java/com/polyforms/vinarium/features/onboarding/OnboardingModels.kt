package com.polyforms.vinarium.features.onboarding

import java.text.Collator
import java.text.Normalizer
import java.util.Locale
import kotlin.math.ceil
import kotlin.math.roundToInt
import kotlin.math.sqrt

/** The steps of the first-launch setup, in order. */
enum class OnboardingStep {
    WELCOME, FIRST_NAME, PRESET, DIMENSIONS, SUMMARY;

    val previous: OnboardingStep? get() = entries.getOrNull(ordinal - 1)
}

object OnboardingLimits {
    /** Rows are labelled A to Z. */
    const val MAX_ROWS = 26
    const val MAX_COLS = 100
    const val MAX_ZONES = 3
}

data class CellarGrid(val rows: Int, val cols: Int)

/** A real wine cooler: its grid is only a starting point, adjusted on the next step. */
data class CellarPreset(val id: String, val brand: String, val model: String, val bottles: Int, val zones: Int) {
    val displayName: String get() = "$brand $model"

    fun defaultGrid(): CellarGrid = gridFor(bottles)

    companion object {
        /** A uniform grid holding at least `bottles`, roughly square with slightly wider rows. */
        fun gridFor(bottles: Int): CellarGrid {
            val count = bottles.coerceAtLeast(1)
            val cols = sqrt(count * 1.4).roundToInt().coerceIn(1, OnboardingLimits.MAX_COLS)
            val rows = ceil(count.toDouble() / cols).toInt()
            if (rows <= OnboardingLimits.MAX_ROWS) return CellarGrid(rows, cols)
            val wider = ceil(count.toDouble() / OnboardingLimits.MAX_ROWS).toInt()
            return CellarGrid(OnboardingLimits.MAX_ROWS, wider.coerceAtMost(OnboardingLimits.MAX_COLS))
        }
    }
}

/** A known cooler, or a size typed by hand. */
sealed interface PresetChoice {
    data class Preset(val preset: CellarPreset) : PresetChoice
    data object Custom : PresetChoice
}

data class PresetSection(val letter: String, val models: List<CellarPreset>)

/** The coolers a search leaves, under the first letter of their brand; `#` last. */
fun presetSections(presets: List<CellarPreset>, search: String): List<PresetSection> {
    val query = search.trim().folded()
    val byName = Collator.getInstance().apply { strength = Collator.SECONDARY }
    return presets
        .filter { it.displayName.folded().contains(query) }
        .groupBy { preset -> preset.brand.take(1).uppercase(Locale.ROOT).takeIf { it in "A".."Z" } ?: "#" }
        .map { (letter, models) -> PresetSection(letter, models.sortedWith { a, b -> byName.compare(a.displayName, b.displayName) }) }
        .sortedWith(compareBy({ it.letter == "#" }, { it.letter }))
}

private fun String.folded() =
    Normalizer.normalize(this, Normalizer.Form.NFD).replace(Regex("\\p{Mn}+"), "").lowercase(Locale.ROOT)
