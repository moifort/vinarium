package com.polyforms.vinarium.shared.platform

import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput

/**
 * While [blocked], every touch on the content is swallowed before it reaches it: rails dimmed under
 * a pill still loading open nothing, as SwiftUI's `allowsHitTesting(false)`.
 */
fun Modifier.blocksTouches(blocked: Boolean): Modifier = if (!blocked) this else pointerInput(Unit) {
    awaitPointerEventScope {
        while (true) {
            awaitPointerEvent(PointerEventPass.Initial).changes.forEach { it.consume() }
        }
    }
}
