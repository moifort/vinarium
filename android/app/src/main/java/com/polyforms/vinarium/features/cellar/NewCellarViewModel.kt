package com.polyforms.vinarium.features.cellar

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.unit.coerceAtMost
import com.polyforms.vinarium.features.onboarding.OnboardingLimits
import com.polyforms.vinarium.features.onboarding.PresetChoice
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException

/** The new cellar's steps: a name, with slots or without, then a commercial model or a custom grid and its dimensions. */
class NewCellarViewModel(private val client: CellarClient = CellarClient.live) {
    enum class Step { NAME, LAYOUT, PRESET, DIMENSIONS }

    sealed interface Outcome {
        data class Created(val cellar: CellarSummary) : Outcome
        data object PremiumRequired : Outcome
        data object Failed : Outcome
    }

    var step by mutableStateOf(Step.NAME)
        private set
    var name by mutableStateOf("")
    var rows by mutableIntStateOf(6)
    var cols by mutableIntStateOf(8)
    var zones by mutableIntStateOf(1)
    var isSubmitting by mutableStateOf(false)
        private set
    var error by mutableStateOf<String?>(null)
    val trimmedName: String get() = name.trim()

    fun next() {
        if (step == Step.NAME && trimmedName.isEmpty() || isSubmitting) return
        step = Step.entries.getOrElse(step.ordinal + 1) { step }
    }

    fun back() {
        if (!isSubmitting) step = Step.entries.getOrElse(step.ordinal - 1) { step }
    }

    fun select(choice: PresetChoice) {
        if (choice is PresetChoice.Preset) {
            val grid = choice.preset.defaultGrid()
            rows = grid.rows.coerceAtMost(OnboardingLimits.MAX_ROWS)
            cols = grid.cols.coerceAtMost(OnboardingLimits.MAX_COLS)
            zones = choice.preset.zones.coerceAtMost(OnboardingLimits.MAX_ZONES)
        }
        next()
    }

    /** Creates the cellar with the grid chosen, or without slots: its name is then enough. */
    suspend fun submit(isOpen: Boolean): Outcome {
        if (trimmedName.isEmpty() || isSubmitting) return Outcome.Failed
        isSubmitting = true
        error = null
        return try {
            Outcome.Created(client.create(trimmedName, if (isOpen) null else CellarSize(rows, cols, zones)))
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            // The store said Premium, the server disagrees (lapsed since): the server is right, the offer comes up.
            if (failure is CellarRefusal && failure.needsPremium) Outcome.PremiumRequired
            else Outcome.Failed.also { error = reportError(failure) }
        } finally {
            isSubmitting = false
        }
    }
}
