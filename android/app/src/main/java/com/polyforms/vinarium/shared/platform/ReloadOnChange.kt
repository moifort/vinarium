package com.polyforms.vinarium.shared.platform

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.shared.DataChanges
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext

/**
 * Runs [reload] after something changed: at once when the screen is the one seen, when it comes back
 * otherwise.
 */
@Composable
fun ReloadOnChange(reload: suspend () -> Unit) {
    val isOnScreen = LocalOnScreen.current
    var isStale by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { DataChanges.notices.collect { isStale = true } }
    val current by rememberUpdatedState(reload)
    LaunchedEffect(isOnScreen, isStale) {
        if (!isOnScreen || !isStale) return@LaunchedEffect
        isStale = false
        withContext(NonCancellable) { current() }
    }
}
