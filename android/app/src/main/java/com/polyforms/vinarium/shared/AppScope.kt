package com.polyforms.vinarium.shared

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.MainScope

/**
 * Where a change the person asked for runs to its end, even once its screen is left: an unstructured
 * `Task {}` on iOS. A read belongs to its screen's own scope.
 */
val appScope: CoroutineScope = MainScope()
