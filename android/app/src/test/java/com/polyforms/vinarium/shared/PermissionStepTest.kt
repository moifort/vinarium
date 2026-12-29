package com.polyforms.vinarium.shared

import com.polyforms.vinarium.shared.platform.PermissionRefusal
import com.polyforms.vinarium.shared.platform.PermissionStep
import com.polyforms.vinarium.shared.platform.permissionStep
import org.junit.Assert.assertEquals
import org.junit.Test

class PermissionStepTest {
    private val once = PermissionRefusal(wasExplainable = false, isExplainable = true)
    private val forGood = PermissionRefusal(wasExplainable = true, isExplainable = false)
    private val unclear = PermissionRefusal(wasExplainable = false, isExplainable = false)

    @Test
    fun `never asked asks`() = assertEquals(PermissionStep.ASK, permissionStep(emptyList()))

    @Test
    fun `refused once asks again`() = assertEquals(PermissionStep.ASK, permissionStep(listOf(once)))

    @Test
    fun `refused for good opens the settings`() = assertEquals(PermissionStep.OPEN_SETTINGS, permissionStep(listOf(once, forGood)))

    @Test
    fun `an unclear refusal asks again, and opens the settings the second time`() {
        assertEquals(PermissionStep.ASK, permissionStep(listOf(unclear)))
        assertEquals(PermissionStep.OPEN_SETTINGS, permissionStep(listOf(unclear, unclear)))
    }
}
