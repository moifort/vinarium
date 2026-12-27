package com.polyforms.vinarium.features.onboarding

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException

/** Where a signed-in account opens, from the launch query. One gate per account. */
class OnboardingGate(
    private val uid: String,
    private val client: OnboardingClient = OnboardingClient.live,
    private val memory: LaunchMemory = LaunchMemory.live,
) {
    sealed interface State {
        data object Loading : State
        data object OnboardingRequired : State
        data object Walled : State
        data object Ready : State
        data class Failed(val message: String) : State
    }

    private var launch: LaunchState? = null

    var state by mutableStateOf<State>(State.Loading)
        private set

    /** An account set up before opens at once on what the last launch said, and stays there offline. */
    suspend fun refresh() {
        val remembered = memory.read(uid)?.takeIf { it.onboardingCompleted }
        if (remembered != null) open(remembered) else state = State.Loading
        try {
            val answer = client.launch()
            memory.write(uid, answer)
            open(answer)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            val message = reportError(failure)
            if (remembered == null) state = State.Failed(message)
        }
    }

    /** The setup was saved: on to the app, or to the wall, without asking the server again. */
    fun markCompleted() {
        val completed = LaunchState(onboardingCompleted = true, hasPlan = launch?.hasPlan ?: false)
        memory.write(uid, completed)
        open(completed)
    }

    private fun open(launch: LaunchState) {
        this.launch = launch
        state = when {
            !launch.onboardingCompleted -> State.OnboardingRequired
            !launch.hasPlan -> State.Walled
            else -> State.Ready
        }
    }
}
