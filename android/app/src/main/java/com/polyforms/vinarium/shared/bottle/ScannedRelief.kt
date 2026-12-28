package com.polyforms.vinarium.shared.bottle

import android.graphics.PointF
import android.graphics.RectF
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** What is cut or moulded in the glass of a scanned bottle (`ScannedBottleRelief.swift`). */
internal class ScannedRelief(private val bottle: ScannedBottle) {
    private val g = bottle.geometry

    /**
     * Facets radiate from the central cartouche, each painted inside the silhouette, leaving the
     * cut glass at the heel transparent.
     */
    fun drawFan(pen: LabelPen) {
        val center = (g.labelTop + g.labelBottom) / 2
        var fan = pen.clip(path(box(0f, g.shoulderStart, g.width, 278 - g.shoulderStart)))
            .translate(g.width / 2, center)
            .scale(g.radius / 96, (center - g.shoulderStart) / 110)
        val facet = path { p ->
            p.moveTo(-3f, 38f)
            p.quadTo(-11f, 78f, -14f, 142f)
            p.lineTo(14f, 142f)
            p.quadTo(11f, 78f, 3f, 38f)
            p.close()
        }
        val cuts = listOf(black(0.42f), black(0.14f), white(0.16f), Ink.CLEAR, black(0.36f))
        val glint = oval(box(-5f, 53f, 7f, 33f))
        for (index in 0 until 28) {
            fan.fill(facet, cuts, PointF(-14f, 0f), PointF(14f, 0f))
            fan.stroke(facet, black(0.25f), 0.5f)
            fan.fill(glint, white(if (index % 3 == 0) 0.2f else 0.07f))
            fan = fan.rotate(360f / 28)
        }
    }

    /** Flutes round the barrel, closer to each other towards its edges. */
    fun drawRibs(count: Int, pen: LabelPen) {
        val x = g.width / 2
        val colors = listOf(black(0.32f), white(0.23f), Ink.CLEAR, black(0.18f))
        for (index in -count until count) {
            val left = x + g.radius * sin(index * PI / (count * 2)).toFloat()
            val right = x + g.radius * sin((index + 1) * PI / (count * 2)).toFloat()
            pen.fill(rounded(box(left, g.shoulderEnd - 5, right - left, 283 - g.shoulderEnd), 2f), colors, PointF(left, 0f), PointF(right, 0f))
        }
    }

    /**
     * Molded glass has the colour of the body. The relief is the offset highlight on the two rims
     * and on each letter, never an opaque sticker.
     */
    fun drawSeal(text: LabelText, pen: LabelPen) {
        val label = bottle.label
        val height = min(36f, min(label.top - g.shoulderStart - 12, g.radius * 0.72f))
        if (height <= 12) return
        val width = height * 1.54f
        val y = min(label.top - height / 2 - 4, g.shoulderEnd - height * 0.26f)
        val seal = box((g.width - width) / 2, y - height / 2, width, height)
        pen.fill(oval(seal), black(0.2f))
        val title = text.appellation ?: text.producer ?: text.name
        for (offset in listOf(0.8f, 0f)) {
            val colour = if (offset == 0f) black(0.75f) else white(0.56f)
            val border = RectF(seal).apply { offset(0f, offset) }
            pen.stroke(oval(border), colour, 1.4f)
            pen.stroke(oval(border.inset(3f)), colour, 0.6f)
            pen.write(
                title.uppercase(), Face.COPPERPLATE_BOLD, height * 0.21f, colour, tracking = 0.4f,
                x = seal.centerX(), y = border.centerY() + height * 0.07f, maxWidth = width * 0.8f,
            )
        }
    }

    /**
     * A moulded wordmark catches light along one edge and shades the other. Left out if the main
     * label already covers the body.
     */
    fun drawMouldedName(text: LabelText, label: RectF, pen: LabelPen) {
        val top = max(g.labelTop, label.bottom) + 10
        val length = g.labelBottom - top - 8
        if (length <= 48) return
        val glass = pen.translate(g.width / 2, top + length / 2).rotate(-90f)
        val size = min(g.labelRadius * 0.8f, length * 0.32f)
        val panel = box(-length / 2, -size * 0.87f, length, size * 1.74f)
        val name = text.producer?.ifEmpty { null } ?: text.name
        for (sign in listOf(-1f, 1f)) {
            val strength = if (sign > 0) 0.55f else 0.5f
            val colour = if (sign > 0) Ink.BLACK else Ink.WHITE
            val offset = sign * size * 0.024f
            glass.stroke(rounded(RectF(panel).apply { offset(offset, offset) }, size * 0.46f), colour.opacity(strength * 0.7f), size * 0.035f)
            glass.write(name, Face.SNELL_ROUNDHAND, size, colour.opacity(strength), x = offset, y = size * 0.27f + offset, maxWidth = length * 0.87f)
        }
    }

    private fun black(opacity: Float) = Ink.BLACK.opacity(opacity)
    private fun white(opacity: Float) = Ink.WHITE.opacity(opacity)
}
