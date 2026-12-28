package com.polyforms.vinarium.shared.components.styles

import androidx.compose.animation.core.SpringSpec
import androidx.compose.animation.core.spring
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.MotionDurationScale
import kotlin.coroutines.coroutineContext
import kotlin.math.PI
import kotlinx.coroutines.delay

/**
 * SwiftUI's springs, so an animation ported from `withAnimation(.smooth)` moves as it does on
 * iOS: a spring of `duration` seconds and `bounce` is one of stiffness (2π / duration)² and
 * damping ratio 1 - bounce.
 */
object Motion {
    fun <T> spring(duration: Double, bounce: Double = 0.0, visibilityThreshold: T? = null): SpringSpec<T> {
        val frequency = 2 * PI / duration
        return spring(dampingRatio = (1 - bounce).toFloat(), stiffness = (frequency * frequency).toFloat(), visibilityThreshold = visibilityThreshold)
    }

    /** `.smooth`: half a second, no bounce. */
    fun <T> smooth(visibilityThreshold: T? = null): SpringSpec<T> = spring(0.5, 0.0, visibilityThreshold)

    /** `.snappy`: half a second, a small bounce. */
    fun <T> snappy(visibilityThreshold: T? = null): SpringSpec<T> = spring(0.5, 0.15, visibilityThreshold)

    /** `.bouncy`: half a second, a clear bounce. */
    fun <T> bouncy(visibilityThreshold: T? = null): SpringSpec<T> = spring(0.5, 0.3, visibilityThreshold)
}

/** Whether the system's animations are off ("Remove animations"), as iOS's Reduce Motion. */
@Composable
fun reduceMotion(): Boolean =
    // The same live scale as Compose's own transitions, a change in the settings included.
    rememberCoroutineScope().coroutineContext[MotionDurationScale]?.scaleFactor == 0f

/** Draws at most thirty times a second: a full-screen shader at the screen's own rate heats the phone for nothing. */
suspend fun everyEffectFrame(draw: (Long) -> Unit): Nothing {
    while (true) {
        withFrameNanos(draw)
        // Short of the next thirtieth, so the wait never skips the frame that falls on it.
        delay(25)
    }
}
