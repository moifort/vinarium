package com.polyforms.vinarium.features.settings

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.role
import com.polyforms.vinarium.graphql.CreateHouseholdInvitationMutation
import com.polyforms.vinarium.graphql.JoinHouseholdMutation
import com.polyforms.vinarium.graphql.RemoveHouseholdMemberMutation
import com.polyforms.vinarium.graphql.RevokeHouseholdInvitationMutation
import com.polyforms.vinarium.graphql.SharingSettingsQuery
import com.polyforms.vinarium.graphql.fragment.HouseholdFields
import com.polyforms.vinarium.graphql.type.HouseholdRole
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.L
import java.net.URI
import java.time.Instant
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale
import kotlinx.coroutines.CancellationException

data class HouseholdMember(val userID: String, val name: String, val isOwner: Boolean = false, val isMe: Boolean = false)

data class HouseholdInvite(val code: String, val expiresAt: Instant?) {
    fun expiryText(zone: ZoneId = ZoneId.systemDefault()): String? =
        expiresAt?.let { DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM).withLocale(Locale.getDefault()).withZone(zone).format(it) }
}

/** The people who share the cellar, and the codes still open. */
data class Household(val members: List<HouseholdMember>, val invitations: List<HouseholdInvite> = emptyList()) {
    val isMine: Boolean get() = members.any { it.isMe && it.isOwner }
}

/** The shareable side of an invitation code (`InvitationLink.swift`). */
object InvitationLink {
    /** Serves the web page of an invitation, and opens the app where it is installed. */
    private const val HOST = "vinarium-prod.web.app"

    /** What that page's button uses to open the app. */
    private const val SCHEME = "vinarium"
    private const val PATH = "rejoindre"

    fun url(code: String) = "https://$HOST/$PATH/$code"

    val mailSubject: String get() = L("Rejoins ma cave sur Vinarium")

    fun mailBody(code: String): String = L("Rejoins ma cave sur Vinarium.\n\nOuvre ce lien depuis ton téléphone :\n%@\n\nOu saisis ce code dans l'app : %@", url(code), code)

    /** The code a link carries, null when it is not an invitation. */
    fun code(link: String): String? {
        val uri = runCatching { URI(link) }.getOrNull() ?: return null
        val path = uri.rawPath.orEmpty().split("/").filter(String::isNotEmpty)
        val code = when {
            uri.scheme == SCHEME && uri.host == PATH -> path.singleOrNull()
            uri.scheme == "https" && uri.host == HOST && path.size == 2 && path[0] == PATH -> path[1]
            else -> null
        }
        return code?.uppercase(Locale.ROOT)?.takeIf { it.matches(Regex("[A-Z0-9]+")) }
    }
}

interface HouseholdClient {
    /** The household, null outside of one, and the viewer's first name. */
    suspend fun sharing(): SharingSummary

    /** The first invitation creates the household. */
    suspend fun invite(name: String): HouseholdInvite
    suspend fun join(code: String, name: String): Household
    suspend fun remove(userID: String): Household
    suspend fun revoke(code: String)

    companion object {
        val live = object : HouseholdClient {
            override suspend fun sharing(): SharingSummary {
                val data = GraphQLClient.fetch(SharingSettingsQuery())
                return SharingSummary(data.me.firstName, data.myHousehold?.householdFields?.let(::household))
            }

            override suspend fun invite(name: String): HouseholdInvite {
                val invite = GraphQLClient.perform(CreateHouseholdInvitationMutation(name), changesData = false).createHouseholdInvitation
                return HouseholdInvite(invite.code, instant(invite.expiresAt))
            }

            override suspend fun join(code: String, name: String) =
                household(GraphQLClient.perform(JoinHouseholdMutation(code, name), allowedWithoutPlan = true).joinHousehold.householdFields)

            override suspend fun remove(userID: String) =
                household(GraphQLClient.perform(RemoveHouseholdMemberMutation(userID), allowedWithoutPlan = true).removeHouseholdMember.householdFields)

            override suspend fun revoke(code: String) {
                GraphQLClient.perform(RevokeHouseholdInvitationMutation(code), changesData = false)
            }
        }

        private fun household(fields: HouseholdFields) = Household(
            fields.members.map { HouseholdMember(it.userId, it.displayName, it.role == HouseholdRole.OWNER, it.isMe) },
            fields.invitations.map { HouseholdInvite(it.code, instant(it.expiresAt)) },
        )

        private fun instant(text: String): Instant? = runCatching { OffsetDateTime.parse(text).toInstant() }.getOrNull()
    }
}

/** The name attached to an invitation or a join: the account's, which the onboarding asks for. */
private fun nameOf(firstName: String?) = firstName?.trim()?.ifEmpty { null } ?: L("Moi")

/** The sharing page: the household as it is, then what is done to it (`SharingSettingsView.swift`). */
class SharingViewModel(initial: SharingSummary?, private val client: HouseholdClient = HouseholdClient.live) {
    var sharing by mutableStateOf(initial)
        private set
    var isLoading by mutableStateOf(initial == null)
        private set
    var loadError by mutableStateOf<String?>(null)
        private set
    var isWorking by mutableStateOf(false)
        private set
    var error by mutableStateOf<String?>(null)
    private val household: Household? get() = sharing?.household

    /** A failed refresh keeps the household already there. */
    suspend fun load() {
        val message = failureOf { sharing = client.sharing() }
        loadError = message.takeIf { sharing == null }
        isLoading = false
    }

    suspend fun invite() = work {
        val invite = client.invite(name)
        val current = household
        if (current != null) show(current.copy(invitations = current.invitations + invite)) else sharing = client.sharing()
    }

    suspend fun join(code: String) = work { show(client.join(code.trim(), name)) }

    suspend fun remove(userID: String) = work { show(client.remove(userID)) }

    suspend fun revoke(code: String) = work {
        client.revoke(code)
        household?.let { current -> show(current.copy(invitations = current.invitations.filter { it.code != code })) }
    }

    /** Within a household, the name the others already see. */
    private val name: String get() = household?.members?.firstOrNull { it.isMe }?.name ?: nameOf(sharing?.firstName)

    private fun show(household: Household) {
        sharing = SharingSummary(sharing?.firstName, household)
    }

    private suspend fun work(operation: suspend () -> Unit) {
        if (isWorking) return
        isWorking = true
        try {
            error = failureOf(operation)
        } finally {
            isWorking = false
        }
    }
}

/** An invitation opened from its link (`JoinHouseholdSheet.swift`). */
class JoinHouseholdViewModel(val code: String, private val client: HouseholdClient = HouseholdClient.live) {
    var isJoining by mutableStateOf(false)
        private set
    var hasJoined by mutableStateOf(false)
        private set
    var error by mutableStateOf<String?>(null)
        private set

    suspend fun join() {
        if (isJoining || hasJoined) return
        isJoining = true
        try {
            // Without a name the household still opens: the account's is not worth a failure.
            val firstName = try {
                client.sharing().firstName
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (unknown: Exception) {
                null
            }
            error = failureOf {
                client.join(code, nameOf(firstName))
                hasJoined = true
            }
        } finally {
            isJoining = false
        }
    }
}
