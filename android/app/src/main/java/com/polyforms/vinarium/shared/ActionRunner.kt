package com.polyforms.vinarium.shared

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CancellationException

/**
 * Runs a change and keeps what it failed with for an alert (`ErrorPresenter.swift`): on a failure the
 * sheet stays open, so the person can try again.
 */
class ActionRunner {
    var message by mutableStateOf<String?>(null)
    var isRunning by mutableStateOf(false)
        private set

    /** True once the operation went through. */
    suspend fun run(operation: suspend () -> Unit): Boolean {
        if (isRunning) return false
        isRunning = true
        try {
            operation()
            return true
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            message = reportError(failure)
            return false
        } finally {
            isRunning = false
        }
    }
}
