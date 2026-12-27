package com.polyforms.vinarium.features.onboarding

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.graphql.LaunchQuery
import com.polyforms.vinarium.graphql.type.Plan
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException

/** Everything the opening of the app needs, read in one round trip. */
data class LaunchState(val onboardingCompleted: Boolean, val hasPlan: Boolean)

fun interface OnboardingClient {
    suspend fun launch(): LaunchState

    companion object {
        val live = OnboardingClient {
            val data = GraphQLClient.fetch(LaunchQuery())
            LaunchState(
                onboardingCompleted = data.me.meFields.onboardingCompleted,
                hasPlan = data.entitlement.entitlementFields.plan != Plan.NONE,
            )
        }
    }
}

/** Where a signed-in account opens, from the launch query. */
class OnboardingGate(private val client: OnboardingClient = OnboardingClient.live) {
    sealed interface State {
        data object Loading : State
        data object OnboardingRequired : State
        data object Walled : State
        data object Ready : State
        data class Failed(val message: String) : State
    }

    var state by mutableStateOf<State>(State.Loading)
        private set

    suspend fun refresh() {
        state = State.Loading
        state = try {
            val launch = client.launch()
            when {
                !launch.onboardingCompleted -> State.OnboardingRequired
                !launch.hasPlan -> State.Walled
                else -> State.Ready
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            State.Failed(reportError(failure))
        }
    }
}
