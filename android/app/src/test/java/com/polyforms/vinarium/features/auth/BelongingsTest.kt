package com.polyforms.vinarium.features.auth

import org.junit.Assert.assertEquals
import org.junit.Test

class BelongingsTest {
    private var owner: String? = "a"
    private var cleared = 0

    /** As the app finds it when it opens: only the disk remembers. */
    private fun opened() = Belongings({ owner }, { owner = it }) { cleared += 1 }

    @Test
    fun `what is kept stays with its account through a relaunch`() {
        opened().follow("a")
        assertEquals(0, cleared)
    }

    @Test
    fun `a session revoked while the app was closed leaves nothing to the next account`() {
        opened().follow(null)
        assertEquals(1, cleared)
        opened().follow("b")
        assertEquals("b", owner)
        assertEquals(2, cleared)
    }
}
