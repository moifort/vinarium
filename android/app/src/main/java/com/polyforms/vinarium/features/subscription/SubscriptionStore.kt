package com.polyforms.vinarium.features.subscription

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.ReadOnlyCellar
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException

/**
 * What the account is entitled to, as the server decides it. Nothing is for sale yet: the app is not
 * on Google Play, so there is no billing to ask, and `offers` stays empty. A subscription bought on an
 * iPhone, or by the household, opens the app here all the same.
 */
class SubscriptionStore(private val client: SubscriptionClient = SubscriptionClient.live) {
    /** Null until the server, or the last launch, has said. */
    var hasPlan by mutableStateOf<Boolean?>(null)
        private set
    var hasHeldPlan by mutableStateOf(false)
        private set
    val offers: List<PremiumOffer> = emptyList()
    val yearlySavings: Double? = null
    var isLoading by mutableStateOf(false)
        private set

    /** An account whose subscription ended looks at its cellar without changing it, until its first change. */
    var isBrowsing by mutableStateOf(false)
        private set

    /** What a restore that found nothing, or failed, says. */
    var message by mutableStateOf<String?>(null)

    /** The wall stands in for the app: no plan, and not looking around its cellar. */
    val isWalled: Boolean get() = hasPlan == false && !isBrowsing

    fun adopt(hasPlan: Boolean, hasHeldPlan: Boolean) {
        this.hasPlan = hasPlan
        if (hasPlan || hasHeldPlan) this.hasHeldPlan = true
        if (hasPlan) stopBrowsing()
    }

    fun browse() {
        isBrowsing = true
        ReadOnlyCellar.isOn = true
    }

    fun stopBrowsing() {
        isBrowsing = false
        ReadOnlyCellar.isOn = false
    }

    /** Asks the server again; a failure keeps what was known. */
    suspend fun refresh(): Boolean {
        if (isLoading) return false
        isLoading = true
        return try {
            val entitlement = client.entitlement()
            adopt(entitlement.hasPlan, entitlement.hasHeldPlan)
            true
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            message = reportError(failure)
            false
        } finally {
            isLoading = false
        }
    }

    /** « Restaurer mes achats » : a subscription taken elsewhere is on the server already. */
    suspend fun restore() {
        if (refresh() && hasPlan != true) message = L("Aucun abonnement à restaurer sur ce compte.")
    }
}

/** The account's subscription, for the screens that say it or offer it. */
val LocalSubscriptions = staticCompositionLocalOf<SubscriptionStore?> { null }
