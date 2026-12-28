package com.polyforms.vinarium.shared

import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow

/**
 * Whether the app is only being looked at: an account whose subscription ended opened its cellar
 * from the wall. Every mutation asks here first; a refused one brings the wall back.
 */
object ReadOnlyCellar {
    @Volatile
    var isOn = false

    private val flow = MutableSharedFlow<Unit>(extraBufferCapacity = 1)

    /** `vinariumSubscriptionNeeded`: a change was attempted without a subscription. */
    val refusals: SharedFlow<Unit> get() = flow

    fun refuseIfOn() {
        if (!isOn) return
        flow.tryEmit(Unit)
        throw ApiError.Domain("PREMIUM_REQUIRED", listOf(L("Un abonnement est nécessaire pour modifier la cave.")))
    }
}
