package com.polyforms.vinarium.features.subscription

import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.ReadOnlyCellar
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class SubscriptionStoreTest {
    private class Server(var answer: () -> Entitlement) : SubscriptionClient {
        override suspend fun entitlement() = answer()
    }

    @After fun open() {
        ReadOnlyCellar.isOn = false
    }

    @Test
    fun `the wall stands only once the server said there is no plan`() {
        val store = SubscriptionStore(Server { error("unused") })
        assertFalse(store.isWalled)
        store.adopt(hasPlan = false, hasHeldPlan = true)
        assertTrue(store.isWalled)
        store.adopt(hasPlan = true, hasHeldPlan = true)
        assertFalse(store.isWalled)
    }

    @Test
    fun `a cellar only looked at refuses every change until a plan comes back`() {
        val store = SubscriptionStore(Server { error("unused") })
        store.adopt(hasPlan = false, hasHeldPlan = true)
        store.browse()
        assertFalse(store.isWalled)
        val refusal = assertThrows(ApiError.Domain::class.java) { ReadOnlyCellar.refuseIfOn() }
        assertEquals("PREMIUM_REQUIRED", refusal.code)
        store.adopt(hasPlan = true, hasHeldPlan = true)
        ReadOnlyCellar.refuseIfOn()
    }

    @Test
    fun `a restore finds a plan taken elsewhere, or says there is none`() = runTest {
        val server = Server { Entitlement(hasPlan = false, hasHeldPlan = false) }
        val store = SubscriptionStore(server)
        store.restore()
        assertEquals("Aucun abonnement à restaurer sur ce compte.", store.message)
        store.message = null
        server.answer = { Entitlement(hasPlan = true, hasHeldPlan = true) }
        store.restore()
        assertNull(store.message)
        assertEquals(true, store.hasPlan)
    }

    @Test
    fun `a failed read keeps the plan known`() = runTest {
        val store = SubscriptionStore(Server { error("panne") })
        store.adopt(hasPlan = true, hasHeldPlan = true)
        assertFalse(store.refresh())
        assertEquals("panne", store.message)
        assertEquals(true, store.hasPlan)
    }
}
