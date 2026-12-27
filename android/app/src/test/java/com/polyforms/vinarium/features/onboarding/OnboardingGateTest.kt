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
    fun `the onboarding comes before the app, whatever the plan`() = runTest {
        suspend fun opened(launch: LaunchState) = OnboardingGate("u1", Server { launch }, Memory()).apply { refresh() }.state
        assertEquals(State.OnboardingRequired, opened(LaunchState(onboardingCompleted = false, hasPlan = false)))
        assertEquals(State.OnboardingRequired, opened(LaunchState(onboardingCompleted = false, hasPlan = true)))
        assertEquals(State.Ready, opened(LaunchState(onboardingCompleted = true, hasPlan = false)))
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
        val told = mutableListOf<Boolean>()
        val gate = OnboardingGate("u1", Server { LaunchState(onboardingCompleted = true, hasPlan = false) }, memory) { told += it.hasPlan }
        gate.refresh()
        assertEquals(listOf(true, false), told)
        // The plan is gone, the cellar it filled is not.
        assertEquals(open.copy(hasPlan = false), memory.read("u1"))
    }

    @Test
    fun `a setup just saved opens the app, and keeps the plan the launch read`() = runTest {
        val memory = Memory()
        val gate = OnboardingGate("u1", Server { LaunchState(onboardingCompleted = false, hasPlan = true) }, memory)
        gate.refresh()
        gate.markCompleted()
        assertEquals(State.Ready to open, gate.state to memory.read("u1"))
        assertNull(memory.read("u2"))
    }
}
