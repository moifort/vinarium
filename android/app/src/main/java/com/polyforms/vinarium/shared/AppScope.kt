package com.polyforms.vinarium.shared

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel

/**
 * Where a change the person asked for runs to its end, even once its screen is left: an unstructured
 * `Task {}` on iOS. A read belongs to its screen's own scope.
 */
val appScope: CoroutineScope = MainScope()

/**
 * The same, for what belongs to the signed-in account: called off when the account changes, so a
 * change started by one is never sent with the token of the next.
 */
val accountScope: CoroutineScope get() = AccountScope.current

object AccountScope {
    internal var current: CoroutineScope = MainScope()
        private set

    fun renew() {
        current.cancel()
        current = MainScope()
    }
}
