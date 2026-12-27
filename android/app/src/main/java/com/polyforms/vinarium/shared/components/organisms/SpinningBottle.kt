package com.polyforms.vinarium.shared.components.organisms

import android.graphics.Bitmap
import android.graphics.Paint
import android.graphics.RectF
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.bottle.BottleGlass
import com.polyforms.vinarium.shared.bottle.BottlePhotograph
import com.polyforms.vinarium.shared.bottle.BottleShape
import com.polyforms.vinarium.shared.bottle.BottleShot
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.Capsule
import com.polyforms.vinarium.shared.bottle.Face
import com.polyforms.vinarium.shared.bottle.Ink
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelLook
import com.polyforms.vinarium.shared.bottle.LabelPen
import com.polyforms.vinarium.shared.bottle.box
import com.polyforms.vinarium.shared.bottle.path
import com.polyforms.vinarium.shared.components.styles.glass
import com.polyforms.vinarium.shared.platform.LocalOnScreen
import kotlin.math.PI
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.sin
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private val shape = BottleShape.BORDEAUX

/** The label wraps the front half, cut in enough strips that the bend never shows. */
private const val SPAN = PI
private const val STRIPS = 48
private val radius = (shape.barrelRight - shape.barrelLeft) / 2
private val labelLength = (radius * SPAN).toFloat()

/**
 * A bottle turning on itself, on the home of an empty cellar: a Grange des Pères 1985 in green
 * Bordeaux glass (`SpinningBottle.swift`). The glass and its light stay still; only the label travels
 * round, cut in thin strips laid on the cylinder. One turn every nine seconds, label face on first.
 */
@Composable
fun SpinningBottle(height: Dp = 330.dp, modifier: Modifier = Modifier) {
    val density = LocalDensity.current.density
    val scale = height.value / 300
    val pixels = scale * density
    val isStill = LocalInspectionMode.current
    val onScreen = LocalOnScreen.current
    var stage by remember { mutableStateOf(if (isStill) stageOf(pixels) else null) }
    var angle by remember { mutableDoubleStateOf(0.0) }
    LaunchedEffect(pixels, onScreen) {
        if (isStill || !onScreen) return@LaunchedEffect
        if (stage == null) stage = withContext(Dispatchers.Default) { stageOf(pixels) }
        val start = withFrameNanos { it } - (angle / (2 * PI) * 9e9).toLong()
        while (true) withFrameNanos { angle = ((it - start) % 9_000_000_000L) / 9e9 * 2 * PI }
    }
    Canvas(modifier.size(width = 100.dp * scale, height = height).clearAndSetSemantics {}) {
        val shown = stage ?: return@Canvas
        val turned = angle
        drawIntoCanvas { canvas ->
            canvas.save()
            canvas.scale(pixels, pixels)
            draw(shown, turned, canvas.nativeCanvas)
            canvas.restore()
        }
    }
}

private class Stage(val table: BottlePhotograph.Turntable, val label: Bitmap)

private fun stageOf(density: Float): Stage? {
    val bottle = BottleStyle(shape, BottleGlass.GREEN, Capsule.BORDEAUX, LabelLook.looks(LabelFamily.CHATEAU)[0]).bottle
    val table = BottlePhotograph.turntable(bottle, density) ?: return null
    val label = BottleShot.flat(labelLength, shape.label.height(), density * 1.35f) { drawLabel(it) } ?: return null
    return Stage(table, label)
}

private val filtered = android.graphics.Paint(android.graphics.Paint.FILTER_BITMAP_FLAG or android.graphics.Paint.ANTI_ALIAS_FLAG)

private fun draw(stage: Stage, angle: Double, canvas: android.graphics.Canvas) {
    val whole = RectF(0f, 0f, 100f, 300f)
    val band = shape.label
    canvas.drawBitmap(stage.table.glass, null, whole, filtered)
    // Each strip lands where its angle on the cylinder projects, nearer the eye in the middle; those facing away are not drawn.
    val center = (shape.barrelLeft + shape.barrelRight) / 2
    val step = SPAN / STRIPS
    val slice = stage.label.width.toFloat() / STRIPS
    val papered = android.graphics.Path()
    for (index in 0 until STRIPS) {
        val from = -SPAN / 2 + index * step - angle
        val to = from + step
        if (cos((from + to) / 2) <= 0) continue
        val x0 = center + radius * sin(from).toFloat()
        val x1 = center + radius * sin(to).toFloat()
        if (x1 <= x0) continue
        val zoom = stage.table.distance / (stage.table.distance - radius * cos((from + to) / 2).toFloat())
        val top = stage.table.eye + (band.top - stage.table.eye) * zoom
        // A hair of overlap, so the seams between strips never show.
        val strip = RectF(x0 - 0.15f, top, x1 + 0.15f, top + band.height() * zoom)
        papered.addRect(strip, android.graphics.Path.Direction.CW)
        val source = android.graphics.Rect((index * slice).toInt(), 0, ceil((index + 1) * slice).toInt().coerceAtMost(stage.label.width), stage.label.height)
        canvas.drawBitmap(stage.label, source, strip, filtered)
    }
    // The light of the round glass does not turn with the label.
    canvas.save()
    canvas.clipPath(papered)
    canvas.drawBitmap(stage.table.shade, null, whole, filtered)
    canvas.restore()
}

/** Cream paper, a thin frame, the domaine in italic and the vintage: proper names, the same in every language. */
private fun drawLabel(pen: LabelPen) {
    val width = labelLength
    val height = shape.label.height()
    val ink = Ink.of(0x1D1916)
    val faded = Ink.of(0x3A332C)
    val x = width / 2
    pen.fill(path(box(0f, 0f, width, height)), Ink.of(0xF3ECDC))
    pen.stroke(path(box(5.8f, 3.9f, width - 11.6f, height - 7.8f)), Ink.of(0x2A2420), 0.55f)
    pen.write("DOMAINE DE LA", Face.GEORGIA, 4.5f, faded, tracking = 1f, x = x, y = 25f, maxWidth = width)
    pen.write("Grange", Face.GEORGIA_ITALIC, 12.7f, ink, x = x, y = 41f, maxWidth = width)
    pen.write("des Pères", Face.GEORGIA_ITALIC, 10.5f, ink, x = x, y = 53.5f, maxWidth = width)
    pen.fill(path(box(x - 10, 62f, 20f, 0.65f)), Ink.of(0x7A2A2A))
    pen.write("1985", Face.GEORGIA, 9f, ink, x = x, y = 76f, maxWidth = width)
    pen.write("LANGUEDOC · VIN ROUGE", Face.GEORGIA, 3.3f, faded, tracking = 0.4f, x = x, y = 88f, maxWidth = width)
}

@Preview
@Composable
private fun SpinningBottlePreview() = PreviewSurface { SpinningBottle() }
