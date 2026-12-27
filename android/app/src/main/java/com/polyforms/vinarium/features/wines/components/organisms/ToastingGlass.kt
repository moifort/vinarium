package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.vector.VectorPainter
import androidx.compose.ui.graphics.vector.rememberVectorPainter
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.tint
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.reduceMotion
import kotlin.math.pow
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive

/**
 * The glass on the disc of a bottle that ends its history tasted. As its layout comes on screen, and on
 * each `replay`, it splits in two, the two glasses clink once with a short flash and come back to the
 * single glass, in 0.86 s. It never loops, and stays still when animations are off.
 */
@Composable
fun ToastingGlass(isActive: Boolean, replay: Int = 0, modifier: Modifier = Modifier) {
    val clock = remember { Animatable(0f) }
    val isStill = reduceMotion() || LocalInspectionMode.current
    LaunchedEffect(isActive, replay, isStill) {
        clock.snapTo(0f)
        if (!isActive || isStill) return@LaunchedEffect
        // A layout coming in fades in over 150 ms: the first clink waits for it.
        if (replay == 0) delay(150)
        clock.animateTo(860f, tween(860, easing = LinearEasing))
    }
    val glass = rememberVectorPainter(Symbol("wineglass"))
    Canvas(modifier.size(38.dp)) { toast(clock.value, glass) }
}

/** One moment of the gesture, from 0 to 860; both ends draw the plain glass. */
private fun DrawScope.toast(ms: Float, glass: VectorPainter) {
    fun phase(start: Float, end: Float) = ((ms - start) / (end - start)).coerceIn(0f, 1f)
    fun ease(start: Float, end: Float) = phase(start, end).let { it * it * (3 - 2 * it) }
    // Split apart, strike (stopping on contact), rebound, then close back.
    val split = ease(0f, 185f)
    val strike = phase(185f, 345f).pow(1.8f)
    val rebound = 1 - (1 - phase(378f, 515f)).pow(3)
    val open = 1 - ease(525f, 765f)
    val distance = (7.85f * split - 2.05f * strike + 1.55f * rebound) * open
    val tilt = (-6 * split + 32 * strike - 23 * rebound) * open
    val lift = (0.95f * split - 1.7f * strike + 1.35f * rebound) * open
    val scale = 1 - 0.17f * split + 0.21f * ease(535f, 765f) - 0.04f * ease(765f, 860f)
    val flash = ease(345f, 373f) - ease(408f, 555f)
    val side = 20.dp.toPx()
    fun one(direction: Int, alpha: Float) {
        if (alpha > 0) translate(direction * distance * density, lift * density) {
            rotate(-direction * tilt) {
                scale(scale) { translate(center.x - side / 2, center.y - side / 2) { with(glass) { draw(Size(side, side), alpha, ColorFilter.tint(Color.White)) } } }
            }
        }
    }
    one(-1, 1f)
    one(1, ease(65f, 145f) - ease(550f, 660f))
    if (flash > 0) for (ray in -1..1) {
        val origin = center - Offset(0f, 6.9f * density)
        rotate(ray * 47f, origin) {
            val length = 3.2f * density * (0.5f + flash * 0.5f)
            val middle = origin.y - (4.7f + 2.1f * ease(345f, 535f)) * density
            drawLine(Color.White.copy(alpha = flash.coerceIn(0f, 1f)), Offset(origin.x, middle - length / 2), Offset(origin.x, middle + length / 2), 1.35f * density, StrokeCap.Round)
        }
    }
}

@Preview
@Composable
private fun ToastingGlassPreview() = PreviewSurface { ToastingGlass(true, modifier = Modifier.padding(16.dp).background(Vinarium.colors.wine, CircleShape)) }
