package com.polyforms.vinarium.features.onboarding

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

/** Where a signed-in account opens, from the launch query. One gate per account. */
class OnboardingGate(
    private val uid: String,
    private val client: OnboardingClient = OnboardingClient.live,
    private val memory: LaunchMemory = LaunchMemory.live,
    /** Told what the launch says of the plan, before the app opens on it. */
    private val onLaunch: (LaunchState) -> Unit = {},
) {
    sealed interface State {
        data object Loading : State
        data object OnboardingRequired : State
        data object Ready : State
        data class Failed(val message: String) : State
    }

    private var launch: LaunchState? = null

    var state by mutableStateOf<State>(State.Loading)
        private set

    /** An account set up before opens at once on what the last launch said, and stays there offline. */
    suspend fun refresh() {
        val kept = memory.read(uid)
        val remembered = kept?.takeIf { it.onboardingCompleted }
        if (remembered != null) open(remembered) else state = State.Loading
        try {
            // A plan its household held leaves no trace on the server: what was seen once is kept.
            val answer = client.launch().let { it.copy(hasHeldPlan = it.hasHeldPlan || kept?.hasHeldPlan == true) }
            memory.write(uid, answer)
            open(answer)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            val message = reportError(failure)
            if (remembered == null) state = State.Failed(message)
        }
    }

    /** The setup was saved: on to the app without asking the server again. */
    fun markCompleted() {
        val completed = (launch ?: LaunchState(onboardingCompleted = true, hasPlan = false)).copy(onboardingCompleted = true)
        memory.write(uid, completed)
        open(completed)
    }

    private fun open(launch: LaunchState) {
        this.launch = launch
        onLaunch(launch)
        state = if (launch.onboardingCompleted) State.Ready else State.OnboardingRequired
    }
}
