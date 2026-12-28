package com.polyforms.vinarium.shared.services

import com.polyforms.vinarium.shared.services.AppSupportGate.State
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class AppSupportGateTest {
    private val answer = """{"minimumSupportedIOSBuild":900,"minimumSupportedAndroidBuild":12,"playStoreUrl":"https://play"}"""

    @Test
    fun `a build under the Android floor is blocked, the iOS floor ignored`() {
        assertEquals(State.UpdateRequired("https://play"), AppSupportGate.stateFor(answer, 11))
        assertEquals(State.Supported, AppSupportGate.stateFor(answer, 12))
    }

    @Test
    fun `an answer that cannot be read blocks nobody`() {
        assertNull(AppSupportGate.stateFor("""{"minimumSupportedIOSBuild":900}""", 1))
        assertNull(AppSupportGate.stateFor("<html>", 1))
        assertNull(AppSupportGate.stateFor("""{"minimumSupportedAndroidBuild":12,"playStoreUrl":""}""", 1))
    }
}
