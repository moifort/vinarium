package com.polyforms.vinarium.features.subscription.components.organisms

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.rememberVectorPainter
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.reduceMotion
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Read off the app's icon, without its darkest corner, which a black page would swallow. */
private val iconGround = listOf(Color(0xFFC92556), Color(0xFFB81A50), Color(0xFFA00F4A))

/**
 * The glass at the top of the wall. As the page comes on screen, the empty glass leans like the
 * icon's, the wine rises in it, and it swings back upright, once, in 1.5 s. With animations off it is
 * the full, still glass.
 */
@Composable
fun WelcomeGlass(
    /** False while the launch curtain still covers the page: the glass waits, empty. */
    isRevealed: Boolean = true,
) {
    val isStill = reduceMotion() || LocalInspectionMode.current
    val tilt = remember { Animatable(0f) }
    val level = remember { Animatable(0f) }
    val scale = remember { Animatable(0.86f) }
    LaunchedEffect(isRevealed, isStill) {
        if (isStill || !isRevealed || level.value > 0f) return@LaunchedEffect
        delay(200)
        launch { scale.animateTo(1f, Motion.bouncy()) }
        launch { level.animateTo(1f, tween(850, delayMillis = 150)) }
        for ((angle, time) in listOf(15f to 400, -9f to 400, 4f to 350, 0f to 350)) tilt.animateTo(angle, tween(time))
    }
    val outline = rememberVectorPainter(Symbol("wineglass"))
    val full = rememberVectorPainter(Symbol("wineglass.fill"))
    Canvas(
        Modifier.size(64.dp).clearAndSetSemantics {}.graphicsLayer {
            transformOrigin = TransformOrigin(0.5f, 1f)
            val size = if (isStill) 1f else scale.value
            scaleX = size
            scaleY = size
            rotationZ = if (isStill) 0f else tilt.value
            // The gradient below colours the glass alone.
            compositingStrategy = CompositingStrategy.Offscreen
        },
    ) {
        with(outline) { draw(size) }
        val risen = if (isStill) 1f else level.value
        clipRect(top = size.height * (1f - risen)) { with(full) { draw(size) } }
        drawRect(Brush.linearGradient(iconGround), blendMode = BlendMode.SrcIn)
    }
}

@Preview
@Composable
private fun WelcomeGlassPreview() = PreviewSurface { Box(Modifier.padding(24.dp)) { WelcomeGlass() } }
