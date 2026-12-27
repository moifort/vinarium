package com.polyforms.vinarium.features.onboarding

import com.polyforms.vinarium.features.onboarding.OnboardingGate.State
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

class OnboardingGateTest {
    private suspend fun opened(client: OnboardingClient) = OnboardingGate(client).apply { refresh() }.state

    @Test
    fun `the onboarding comes before the subscription, and the subscription before the app`() = runTest {
        assertEquals(State.OnboardingRequired, opened { LaunchState(onboardingCompleted = false, hasPlan = false) })
        assertEquals(State.Walled, opened { LaunchState(onboardingCompleted = true, hasPlan = false) })
        assertEquals(State.Ready, opened { LaunchState(onboardingCompleted = true, hasPlan = true) })
    }

    @Test
    fun `a failed launch says why`() = runTest {
        assertEquals(State.Failed("panne"), opened { error("panne") })
    }
}
