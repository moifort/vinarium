package com.polyforms.vinarium.features.settings

import java.time.Instant
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private val me = HouseholdMember("1", "Camille", isOwner = true, isMe = true)
private val julien = HouseholdMember("2", "Julien")

/** A household held in memory, open to whoever has a code. */
internal class Sharing(var household: Household? = Household(listOf(me, julien)), private val firstName: String? = "Camille") : HouseholdClient {
    val calls = mutableListOf<String>()
    var failure: Exception? = null
    private fun call(name: String) {
        calls += name
        failure?.let { throw it }
    }

    override suspend fun sharing(): SharingSummary {
        call("sharing")
        return SharingSummary(firstName, household)
    }

    override suspend fun invite(name: String): HouseholdInvite {
        call("invite $name")
        val invite = HouseholdInvite("NEW", Instant.EPOCH)
        val current = household ?: Household(listOf(me))
        household = current.copy(invitations = current.invitations + invite)
        return invite
    }

    override suspend fun join(code: String, name: String): Household {
        call("join $code $name")
        return Household(listOf(julien.copy(isOwner = true), me.copy(isOwner = false))).also { household = it }
    }

    override suspend fun remove(userID: String): Household {
        call("remove $userID")
        return checkNotNull(household).let { it.copy(members = it.members.filter { member -> member.userID != userID }) }.also { household = it }
    }

    override suspend fun revoke(code: String) = call("revoke $code")
}

class HouseholdTest {
    @Test
    fun `an invitation opens from its page or its button, and nothing else does`() {
        assertEquals("K7M2QX", InvitationLink.code(InvitationLink.url("K7M2QX")))
        assertEquals("K7M2QX", InvitationLink.code("vinarium://rejoindre/k7m2qx"))
        for (link in listOf(
            "https://vinarium-prod.web.app/rejoindre/", "https://vinarium-prod.web.app/autre/K7M2QX", "https://example.com/rejoindre/K7M2QX", "http://vinarium-prod.web.app/rejoindre/K7M2QX",
            "vinarium://rejoindre", "vinarium://autre/K7M2QX", "https://vinarium-prod.web.app/rejoindre/K7M2QX/plus", "pas un lien",
            "vinarium://rejoindre/%20", "https://vinarium-prod.web.app/rejoindre/%20%20", "vinarium://rejoindre/K7%2FM2",
        )) assertNull(link, InvitationLink.code(link))
    }

    @Test
    fun `the first invitation creates the household, the next one joins it`() = runTest {
        val client = Sharing(household = null)
        val model = SharingViewModel(SharingSummary("Camille"), client)
        model.invite()
        assertEquals(listOf("invite Camille", "sharing"), client.calls)
        assertEquals(1, model.sharing?.household?.invitations?.size)
        model.invite()
        assertEquals("invite Camille", client.calls.last())
        assertEquals(2, model.sharing?.household?.invitations?.size)
    }

    @Test
    fun `a revoked code and a removed member leave the page`() = runTest {
        val client = Sharing(Household(listOf(me, julien), listOf(HouseholdInvite("A", null), HouseholdInvite("B", null))))
        val model = SharingViewModel(null, client)
        assertTrue(model.isLoading)
        model.load()
        model.revoke("A")
        assertEquals(listOf("B"), model.sharing?.household?.invitations?.map { it.code })
        model.remove("2")
        assertEquals(listOf(me), model.sharing?.household?.members)
        assertEquals("Camille", model.sharing?.firstName)
    }

    @Test
    fun `a failure is said, and the household stays`() = runTest {
        val client = Sharing()
        val model = SharingViewModel(null, client)
        model.load()
        client.failure = IllegalStateException("panne")
        model.revoke("A")
        assertNotNull(model.error)
        assertFalse(model.isWorking)
        model.load()
        assertNull(model.loadError)
        assertEquals(2, model.sharing?.household?.members?.size)
    }

    @Test
    fun `a code typed is joined without its spaces, under the account's name`() = runTest {
        val client = Sharing(household = null)
        val model = SharingViewModel(SharingSummary(" Camille "), client)
        model.join(" K7M2QX ")
        assertEquals(listOf("join K7M2QX Camille"), client.calls)
        assertFalse(checkNotNull(model.sharing?.household).isMine)
    }

    @Test
    fun `a link is joined once, and again only after a failure`() = runTest {
        val client = Sharing(household = null)
        val model = JoinHouseholdViewModel("K7M2QX", client)
        client.failure = IllegalStateException("panne")
        model.join()
        assertNotNull(model.error)
        assertFalse(model.hasJoined)
        client.failure = null
        model.join()
        model.join()
        assertTrue(model.hasJoined)
        assertNull(model.error)
        assertEquals("join K7M2QX Camille", client.calls.last())
        assertEquals(1, client.calls.count { it == "join K7M2QX Camille" })
    }
}
