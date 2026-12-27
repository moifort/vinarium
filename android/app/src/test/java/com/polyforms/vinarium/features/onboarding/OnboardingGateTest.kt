package com.polyforms.vinarium.features.onboarding

import com.polyforms.vinarium.features.onboarding.OnboardingGate.State
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class OnboardingGateTest {
    private class Server(var answer: () -> LaunchState) : OnboardingClient {
        override suspend fun launch() = answer()
        override suspend fun complete(firstName: String, rows: Int, cols: Int, zones: Int) = Unit
    }

    private class Memory(val kept: MutableMap<String, LaunchState> = mutableMapOf()) : LaunchMemory {
        override fun read(uid: String) = kept[uid]
        override fun write(uid: String, launch: LaunchState) {
            kept.clear()
            kept[uid] = launch
        }
        override fun clear() = kept.clear()
    }

    private val open = LaunchState(onboardingCompleted = true, hasPlan = true)

    @Test
    fun `the onboarding comes before the subscription, and the subscription before the app`() = runTest {
        suspend fun opened(launch: LaunchState) = OnboardingGate("u1", Server { launch }, Memory()).apply { refresh() }.state
        assertEquals(State.OnboardingRequired, opened(LaunchState(onboardingCompleted = false, hasPlan = false)))
        assertEquals(State.OnboardingRequired, opened(LaunchState(onboardingCompleted = false, hasPlan = true)))
        assertEquals(State.Walled, opened(LaunchState(onboardingCompleted = true, hasPlan = false)))
        assertEquals(State.Ready, opened(open))
    }

    @Test
    fun `a first launch that fails says why`() = runTest {
        val gate = OnboardingGate("u1", Server { error("panne") }, Memory())
        gate.refresh()
        assertEquals(State.Failed("panne"), gate.state)
    }

    @Test
    fun `an account set up before opens without the network, and another one does not`() = runTest {
        val memory = Memory()
        OnboardingGate("u1", Server { open }, memory).refresh()
        val offline = Server { error("panne") }
        assertEquals(State.Ready, OnboardingGate("u1", offline, memory).apply { refresh() }.state)
        assertEquals(State.Failed("panne"), OnboardingGate("u2", offline, memory).apply { refresh() }.state)
    }

    @Test
    fun `a remembered account opens before the server answers, a setup never finished does not`() = runTest {
        suspend fun whileAsking(kept: LaunchState): State {
            lateinit var gate: OnboardingGate
            var seen: State? = null
            gate = OnboardingGate("u1", Server { seen = gate.state; open }, Memory(mutableMapOf("u1" to kept)))
            gate.refresh()
            return checkNotNull(seen)
        }
        assertEquals(State.Ready, whileAsking(open))
        assertEquals(State.Loading, whileAsking(open.copy(onboardingCompleted = false)))
    }

    @Test
    fun `the server has the last word on what was remembered`() = runTest {
        val memory = Memory(mutableMapOf("u1" to open))
        val gate = OnboardingGate("u1", Server { open.copy(hasPlan = false) }, memory)
        gate.refresh()
        assertEquals(State.Walled, gate.state)
        assertEquals(open.copy(hasPlan = false), memory.read("u1"))
    }

    @Test
    fun `a setup just saved leads to the wall or to the app, by the plan`() = runTest {
        suspend fun afterSetup(hasPlan: Boolean): Pair<State, LaunchState?> {
            val memory = Memory()
            val gate = OnboardingGate("u1", Server { LaunchState(onboardingCompleted = false, hasPlan) }, memory)
            gate.refresh()
            gate.markCompleted()
            assertNull(memory.read("u2"))
            return gate.state to memory.read("u1")
        }
        assertEquals(State.Ready to open, afterSetup(hasPlan = true))
        assertEquals(State.Walled to open.copy(hasPlan = false), afterSetup(hasPlan = false))
    }
}
