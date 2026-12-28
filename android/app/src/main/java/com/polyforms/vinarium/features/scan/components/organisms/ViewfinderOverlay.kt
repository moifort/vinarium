package com.polyforms.vinarium.features.scan.components.organisms

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.scan.CameraGuidance
import com.polyforms.vinarium.features.scan.Viewfinder
import com.polyforms.vinarium.shared.L

/**
 * The frame the bottle stands in. It is what the photo keeps, not a decoration: the camera exposes
 * inside it and cuts the shot around it (`ViewfinderOverlay.swift`).
 */
@Composable
fun ViewfinderOverlay(guidance: CameraGuidance, modifier: Modifier = Modifier) = BoxWithConstraints(modifier.fillMaxSize()) {
    val tint by animateColorAsState(guidance.tint, tween(200), label = "corners")
    val density = LocalDensity.current
    val frame = Viewfinder.frame(Size(constraints.maxWidth.toFloat(), constraints.maxHeight.toFloat()))
    Canvas(Modifier.fillMaxSize()) {
        val radius = 26.dp.toPx()
        clipPath(Path().apply { addRoundRect(RoundRect(frame, CornerRadius(radius))) }, ClipOp.Difference) { drawRect(Color.Black.copy(alpha = 0.45f)) }
        drawPath(corners(frame, radius, 44.dp.toPx()), tint, style = Stroke(4.dp.toPx(), cap = StrokeCap.Round))
    }
    Box(Modifier.fillMaxWidth().offset(y = with(density) { frame.bottom.toDp() } + 14.dp), Alignment.Center) { CameraGuidancePill(guidance, L("Bouteille entière dans le cadre")) }
}

private fun corners(frame: Rect, radius: Float, arm: Float) = Path().apply {
    for (corner in listOf(frame.topLeft, frame.topRight, frame.bottomRight, frame.bottomLeft)) {
        val x = if (corner.x == frame.left) 1 else -1
        val y = if (corner.y == frame.top) 1 else -1
        moveTo(corner.x, corner.y + y * arm)
        lineTo(corner.x, corner.y + y * radius)
        quadraticTo(corner.x, corner.y, corner.x + x * radius, corner.y)
        lineTo(corner.x + x * arm, corner.y)
    }
}

@Preview
@Composable
private fun ViewfinderOverlayPreview() = PreviewSurface(dark = true) { ViewfinderOverlay(CameraGuidance.READY) }
