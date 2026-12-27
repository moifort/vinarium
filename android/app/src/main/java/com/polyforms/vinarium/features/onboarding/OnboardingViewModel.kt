package com.polyforms.vinarium.features.onboarding

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.shared.AnalyticsEvent
import com.polyforms.vinarium.shared.reportError
import com.polyforms.vinarium.shared.track
import kotlinx.coroutines.CancellationException

class OnboardingViewModel(private val client: OnboardingClient = OnboardingClient.live) {
    var step by mutableStateOf(OnboardingStep.WELCOME)
    var firstName by mutableStateOf("")
    var rows by mutableIntStateOf(6)
    var cols by mutableIntStateOf(8)
    var zones by mutableIntStateOf(1)
    var error by mutableStateOf<String?>(null)
    var isSubmitting by mutableStateOf(false)
        private set

    private var choice: PresetChoice? = null

    val trimmedFirstName: String get() = firstName.trim()

    private val canSubmit: Boolean
        get() = trimmedFirstName.isNotEmpty() &&
            rows in 1..OnboardingLimits.MAX_ROWS &&
            cols in 1..OnboardingLimits.MAX_COLS &&
            zones in 1..OnboardingLimits.MAX_ZONES

    /** Records the choice, and fills the dimensions from a known cooler. */
    fun select(choice: PresetChoice) {
        this.choice = choice
        if (choice !is PresetChoice.Preset) return
        val grid = choice.preset.defaultGrid()
        rows = grid.rows
        cols = grid.cols
        zones = choice.preset.zones.coerceAtMost(OnboardingLimits.MAX_ZONES)
    }

    /** Saves the name and the cellar; true once the server took them, and busy until the screen leaves. */
    suspend fun submit(): Boolean {
        if (!canSubmit || isSubmitting) return false
        isSubmitting = true
        error = null
        return try {
            client.complete(trimmedFirstName, rows, cols, zones)
            track(AnalyticsEvent.OnboardingCompleted(rows, cols, fromPreset = choice is PresetChoice.Preset))
            true
        } catch (cancelled: CancellationException) {
            isSubmitting = false
            throw cancelled
        } catch (failure: Exception) {
            isSubmitting = false
            error = reportError(failure)
            false
        }
    }
}
