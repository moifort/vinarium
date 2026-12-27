package com.polyforms.vinarium.shared.bottle

import android.graphics.Matrix
import android.graphics.Path
import android.graphics.PointF
import android.graphics.RectF
import com.polyforms.vinarium.shared.bottle.LabelTraits.BandPlace
import com.polyforms.vinarium.shared.bottle.LabelTraits.Cut
import com.polyforms.vinarium.shared.bottle.LabelTraits.Emblem
import com.polyforms.vinarium.shared.bottle.LabelTraits.Shape
import com.polyforms.vinarium.shared.bottle.LabelTraits.Silhouette
import com.polyforms.vinarium.shared.bottle.LabelTraits.Typeface
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.tan

/** The label a scan read, drawn flat as the photo showed it (`ScannedBottleLabel.swift`). */
internal class ScannedLabel(bottle: ScannedBottle) {
    private val traits = bottle.traits
    private val silhouette = bottle.silhouette
    private val isVertical = bottle.isVertical

    /** Whether the label carries gold leaf its paper does not drown. */
    val isGilded: Boolean
        get() {
            val golden = (traits.metallic && traits.accent?.let(::isSilver) != true) ||
                (traits.titleMetallic == true && !isSilver(traits.ink))
            val gap = channels(traits.paper).zip(channels(GOLD)).sumOf { (a, b) -> (a - b) * (a - b) }
            return golden && gap > 110 * 110
        }

    /**
     * Draws the paper flat over `sheet`. It turns round the glass afterwards, so what is read keeps
     * to the `visible` width in its middle.
     */
    fun drawPaper(text: LabelText, legible: Boolean, sheet: RectF, visible: Float, context: LabelPen) {
        val direct = traits.directPrint == true
        val medallion = traits.shape == Shape.OVAL
        // The narrowest collar and a full wrap use the same artwork.
        val unit = min(1f, min(sheet.width(), sheet.height()) / 82)
        // The metal rim of a carafe's medallion stands round its paper.
        val rect = if (medallion && silhouette == Silhouette.DECANTER) sheet.inset(4.8f * unit) else sheet
        val paper = outline(rect)
        val ink = Ink.of(traits.ink)
        val ornament = Ink.of(traits.accent ?: traits.ink)
        val metal = Ink.of(if (traits.accent?.let(::isSilver) == true) SILVER else GOLD)
        val motif = if (traits.metallic) metal else ornament
        if (!direct) {
            if (medallion && silhouette == Silhouette.DECANTER) {
                val rim = oval(rect.inset(-4 * unit))
                context.fill(rim, Ink.BLACK.opacity(0.35f))
                context.stroke(rim, metal, 1.4f * unit)
            }
            context.fill(paper, Ink.of(traits.paper))
        }
        val print = context.clip(paper)

        // The band takes its place first; the rest of the label is laid out in what it leaves.
        val bandColour = traits.bandColor ?: traits.accent ?: traits.ink
        val crown = crown(rect)
        val zone = RectF(rect.left, rect.top + crown, rect.right, rect.bottom)
        var strip: RectF? = null
        val place = traits.bandPlace
        if (traits.band && place != null && place != BandPlace.MIDDLE && !medallion) {
            val height = rect.height() * 0.115f
            strip = box(rect.left, if (place == BandPlace.TOP) zone.top else zone.bottom - height, rect.width(), height)
            if (place == BandPlace.TOP) zone.top += height else zone.bottom -= height
        }
        if (traits.cut == Cut.CRENELLATED && crown > 0 && !direct) drawWall(rect, crown, print)
        if (traits.frame) {
            for (inset in listOf(3f, 4.6f)) {
                val d = inset * unit
                val plain = strip != null || (traits.cut != null && traits.cut != Cut.STRAIGHT && traits.cut != Cut.ARCHED)
                print.stroke(if (plain) path(zone.inset(d)) else outline(rect.inset(d)), motif, (if (inset == 3f) 0.9f else 0.35f) * unit)
            }
        }
        val x = rect.centerX()
        val h = zone.height()
        val width = (min(rect.width(), visible) - (if (traits.frame) 13 else 7) * unit) * (if (medallion) 0.93f else 1f)
        val face = when (traits.typeface) {
            Typeface.GARALDE -> Face.BASKERVILLE_BOLD
            Typeface.DIDONE -> Face.DIDOT_BOLD
            Typeface.GEOMETRIC_SANS -> Face.AVENIR_HEAVY
            Typeface.HUMANIST_SANS -> Face.OPTIMA_BOLD
            Typeface.BLACKLETTER -> Face.BLACKLETTER
            Typeface.SLAB -> Face.SLAB
            Typeface.HAND -> Face.HAND
            Typeface.SCRIPT -> Face.SNELL_ROUNDHAND
        }
        val name = cased(text.name)
        fun mentions(title: String) = listOfNotNull(text.kind, text.appellation, text.classification)
            .filter { it.isNotEmpty() && !title.contains(it, ignoreCase = true) }

        if (isVertical && h > rect.width() * 1.6f) {
            drawVertical(name, face, rect, ink, ornament, print)
            return
        }
        if (medallion && silhouette == Silhouette.TAPEREDROSE && traits.emblem != Emblem.NONE && !traits.band &&
            traits.capitals && name.length in 2..12 && rect.width() / h in 0.8f..1.25f
        ) {
            drawRoundel(name, mentions(name).firstOrNull(), text.vintage, face, rect, ink, motif, print)
            return
        }
        if (medallion && silhouette == Silhouette.DECANTER && !traits.band) {
            val grade = text.name.split(" ").lastOrNull { it.isNotEmpty() }
            if (grade != null && grade.uppercase().replace(".", "") in setOf("VS", "VSOP", "XO", "XXO")) {
                val house = text.name.substringBeforeLast(grade).trim().ifEmpty { null } ?: text.producer
                drawCartouche(house, grade, mentions(name).firstOrNull(), face, rect, ink, motif, print)
                return
            }
        }

        val prominent = traits.typeface == Typeface.BLACKLETTER || traits.typeface == Typeface.SCRIPT
        val titleSize = min(width * (if (legible) 0.34f else 0.28f), h * (if (prominent) 0.30f else 0.21f))
        // A name that climbs needs its height too, and leaves what the estate is beside it, level.
        val slant = ((traits.titleSlant ?: 0) * PI / 180).toFloat()
        val climb = abs(tan(slant))
        val run = if (climb > 0) min(width, 0.3f * h / climb) else width
        val estate = if (climb > 0) LabelText.estate(text.titles.last()) else null
        val titles = (estate?.let { listOf(it.second) } ?: text.titles).map(::cased)
        var set = print.wrap(titles, face, titleSize, titleSize * 0.66f, run, if (name.length <= 10) 1 else 2)
        if (climb > 0 && set.first.size > 1) {
            val single = print.wrap(titles, face, titleSize, titleSize * 0.66f, run, 1)
            if (single.second >= titleSize * 0.34f) set = single
        }
        val (lines, measured, title) = set
        val others = mentions(title)
        val detail = if (strip == null) others.firstOrNull() else others.drop(1).firstOrNull()
        // A castle wall is the castle: no second one on it.
        val emblem = if (traits.cut == Cut.CRENELLATED && traits.emblem == Emblem.CASTLE) Emblem.NONE else traits.emblem
        val size = if (lines.size == 1) measured else min(measured, h * (if (climb > 0) 0.12f else 0.145f))
        // A band at the foot takes the vintage's place: the year goes to the empty top.
        val crowned = strip != null && traits.bandPlace == BandPlace.BOTTOM && emblem == Emblem.NONE && text.producer.isNullOrEmpty()
        val center = zone.centerY() + (if (crowned) 0.06f else if (emblem == Emblem.NONE) -0.035f else 0.04f) * h
        // Keep descenders clear of the lower band, even for a two-line title.
        val lastBaseline = zone.top + (if (crowned) 0.78f else 0.67f) * h - size * 0.22f
        val titleY = min(center + size * (if (lines.size == 1) 0.33f else -0.17f), lastBaseline - (lines.size - 1) * size)
        if (emblem != Emblem.NONE) {
            val scale = min(h / (if (lines.size == 1) 82 else 115), width / (if (medallion) 56 else 40))
            drawEmblem(print.translate(x, zone.top + h * (if (lines.size == 1) 0.245f else 0.208f)).scale(scale), motif, ink)
        } else if (!text.producer.isNullOrEmpty() && !name.contains(text.producer, ignoreCase = true)) {
            print.write(
                text.producer.uppercase(), Face.COPPERPLATE_BOLD, h * 0.068f, ink, tracking = 0.6f,
                x = x, y = zone.top + h * 0.22f, maxWidth = width * (if (medallion) 0.65f else 0.84f),
            )
        }
        if (estate != null) {
            print.write(
                cased(estate.first), face, h * 0.085f, ink, x = if (slant > 0) x - width / 2 else x + width / 2, y = titleY - size * 1.3f,
                align = if (slant > 0) Align.LEADING else Align.TRAILING, maxWidth = width * 0.45f,
            )
        }
        val titleInk = if (traits.titleMetallic == true) Ink.of(if (isSilver(traits.ink)) SILVER else GOLD) else ink
        // The letters stand, their baseline climbs.
        val sloped = if (climb == 0f) print else print.concat(
            Matrix().apply { setValues(floatArrayOf(1f, 0f, 0f, -tan(slant), 1f, x * tan(slant), 0f, 0f, 1f)) },
        )
        lines.forEachIndexed { index, line ->
            sloped.write(
                line, face, size, titleInk, tracking = if (direct && traits.capitals) size * 0.08f else 0f,
                x = x, y = titleY + index * size, maxWidth = run,
            )
        }
        if (strip != null) {
            print.fill(path(strip), Ink.of(bandColour))
            others.firstOrNull()?.let { mention ->
                val leaf = (traits.metallic || traits.titleMetallic == true) && luma(bandColour) < 90
                print.write(
                    mention.uppercase(), Face.COPPERPLATE_BOLD, strip.height() * 0.56f, if (leaf) metal else contrastingInk(bandColour),
                    tracking = 0.8f * unit, x = x, y = strip.centerY() + strip.height() * 0.2f, maxWidth = width * 0.86f,
                )
            }
        }

        val bandY = zone.top + h * 0.75f
        val stripLabel = direct && traits.band && silhouette == Silhouette.BOURBON
        if (stripLabel) {
            // Only the small strip below the silk-screened name is paper.
            val under = box(rect.left, bandY - h * 0.05f, rect.width() * (if (text.vintage == null) 1f else 0.74f), h * 0.24f)
            print.fill(path(under), Ink.of(traits.paper))
            print.fill(path(box(under.left, under.top, under.width(), under.height() * 0.21f)), motif)
            detail?.let {
                print.write(
                    it.uppercase(), Face.COPPERPLATE_BOLD, h * 0.08f, contrastingInk(traits.paper), tracking = unit * 0.7f,
                    x = under.centerX(), y = under.centerY() + h * 0.04f, maxWidth = under.width() * 0.9f,
                )
            }
        } else if (traits.band && strip == null) {
            print.fill(path(box(rect.left, bandY - h * 0.063f, rect.width(), h * 0.126f)), Ink.of(bandColour))
        }
        if (detail != null && !stripLabel) {
            print.write(
                detail.uppercase(), Face.COPPERPLATE_BOLD, h * 0.069f, if (traits.band && strip == null) contrastingInk(bandColour) else ink,
                tracking = 0.7f * unit, x = x, y = if (crowned && text.vintage != null) zone.top + 0.92f * h else bandY + 0.022f * h,
                maxWidth = width * (if (medallion) 0.66f else if (crowned) 0.92f else 0.79f),
            )
        }
        if (text.vintage != null && crowned) {
            print.write(
                text.vintage.toString(), Face.BASKERVILLE_BOLD, h * 0.08f, ink, tracking = 0.8f * unit, x = x, y = zone.top + h * 0.13f,
                maxWidth = width * 0.45f,
            )
            // The one lit window of the tower the paper stands for.
            if (traits.cut == Cut.CRENELLATED && traits.emblem == Emblem.CASTLE) {
                val radius = h * 0.02f
                val pane = Path().apply {
                    addRoundRect(
                        box(x - radius, zone.top + h * 0.175f, h * 0.04f, h * 0.06f),
                        floatArrayOf(radius, radius, radius, radius, 0f, 0f, 0f, 0f), Path.Direction.CW,
                    )
                }
                print.fill(pane, motif)
            }
        } else if (text.vintage != null) {
            print.write(
                text.vintage.toString(), Face.BASKERVILLE_BOLD, h * 0.086f, ink, x = if (stripLabel) x + rect.width() * 0.36f else x,
                y = zone.top + h * 0.889f, maxWidth = width * (if (stripLabel) 0.2f else 0.45f),
            )
        } else if (silhouette == Silhouette.CLAVELIN && text.producer != null && traits.emblem != Emblem.NONE) {
            print.write(
                text.producer, Face.SNELL_ROUNDHAND, h * 0.1f, motif, x = x + width * 0.25f, y = zone.top + h * 0.88f, maxWidth = width * 0.34f,
            )
        }
    }

    private fun cased(word: String) = if (traits.capitals) word.uppercase() else word

    /** The name down the strip of paper, over the brewer's red seal. */
    private fun drawVertical(name: String, face: Face, rect: RectF, ink: Ink, seal: Ink, pen: LabelPen) {
        val stamp = rect.width() * 0.34f
        pen.fill(oval(box(rect.centerX() - stamp / 2, rect.bottom - stamp * 1.8f, stamp, stamp)), seal)
        val room = rect.height() - stamp * 2.6f
        val size = rect.width() * 0.46f
        pen.translate(rect.centerX(), rect.top + stamp * 0.5f + room / 2).rotate(90f)
            .write(name, face, size, ink, x = 0f, y = size * 0.34f, maxWidth = room)
    }

    /** What the cut of the paper takes from its top, where nothing is written. */
    private fun crown(rect: RectF): Float = when {
        traits.shape == Shape.OVAL || traits.shape == Shape.SHIELD -> 0f
        else -> rect.height() * when (traits.cut) {
            Cut.ARCHED -> 0.05f
            Cut.CRENELLATED -> 0.2f
            Cut.SCALLOPED, Cut.TORN -> 0.04f
            Cut.STRAIGHT, Cut.NOTCHED, null -> 0f
        }
    }

    /**
     * The parapet a crenellated paper stands for: its courses of stone, and the row of pointed
     * arches under the battlements.
     */
    private fun drawWall(rect: RectF, crown: Float, pen: LabelPen) {
        val shade = Ink.of(Ink.shade(traits.paper, 0.5f))
        val course = rect.height() * 0.035f
        val stone = course * 2.6f
        var row = 0
        var y = rect.top + crown
        while (y < rect.bottom) {
            var column = 0
            var x = rect.left - (if (row % 2 == 0) 0f else stone / 2)
            while (x < rect.right) {
                column++
                // A few stones only, the way an engraver suggests a wall.
                if ((row * 7 + column * 5) % 6 < 2) pen.stroke(path(box(x, y, stone, course)), shade.opacity(0.16f), 0.35f)
                x += stone
            }
            y += course
            row++
        }
        val foot = rect.top + crown * 0.42f
        val arch = rect.width() / max(10, (rect.width() / 5.2f).toInt())
        pen.stroke(path { p -> p.moveTo(rect.left, foot); p.lineTo(rect.right, foot) }, shade.opacity(0.55f), 0.6f)
        var x = rect.left
        while (x < rect.right - arch / 2) {
            val tip = PointF(x + arch / 2, foot + crown * 0.06f)
            val spring = foot + crown * 0.34f
            val base = foot + crown * 0.5f
            val at = x
            val ogive = path { p ->
                p.moveTo(at + arch * 0.1f, base)
                p.lineTo(at + arch * 0.1f, spring)
                p.quadTo(at + arch * 0.14f, foot + crown * 0.16f, tip.x, tip.y)
                p.quadTo(at + arch * 0.86f, foot + crown * 0.16f, at + arch * 0.9f, spring)
                p.lineTo(at + arch * 0.9f, base)
            }
            pen.fill(ogive, listOf(shade.opacity(0.5f), shade.opacity(0f)), PointF(0f, tip.y), PointF(0f, base))
            pen.stroke(ogive, shade.opacity(0.5f), 0.35f)
            x += arch
        }
    }

    /** Only elevate a cognac designation when it is actually part of the name. */
    private fun drawCartouche(house: String?, grade: String, detail: String?, face: Face, rect: RectF, ink: Ink, accent: Ink, pen: LabelPen) {
        val h = rect.height()
        val w = rect.width()
        drawEmblem(pen.translate(rect.centerX(), rect.top + h * 0.23f).scale(min(h / 100, w / 70)), ink, ink)
        house?.let { pen.write(cased(it), face, h * 0.13f, ink, x = rect.centerX(), y = rect.top + h * 0.45f, maxWidth = w * 0.8f) }
        pen.write(grade.uppercase(), Face.DIDOT_BOLD, h * 0.26f, accent, x = rect.centerX(), y = rect.top + h * 0.70f, maxWidth = w * 0.64f)
        detail?.let {
            pen.write(
                it.uppercase(), Face.COPPERPLATE_BOLD, h * 0.065f, ink, tracking = w * 0.012f, x = rect.centerX(), y = rect.top + h * 0.81f,
                maxWidth = w * 0.49f,
            )
        }
    }

    /** The small Provence medallion leaves the centre free for the motif. */
    private fun drawRoundel(name: String, detail: String?, vintage: Int?, face: Face, rect: RectF, ink: Ink, accent: Ink, pen: LabelPen) {
        val local = pen.translate(rect.centerX(), rect.centerY()).scale(rect.width() / 100, rect.height() / 100)
        val step = min(0.48f, 2.22f / name.length)
        name.forEachIndexed { index, letter ->
            val angle = (index - (name.length - 1) / 2f) * step
            local.rotate((angle * 180 / PI).toFloat()).write(letter.toString(), face, 12f, ink, x = 0f, y = -30f, maxWidth = 29 * step)
        }
        detail?.let { local.write(it.uppercase(), Face.COPPERPLATE_BOLD, 8f, ink, tracking = 1f, x = 0f, y = 30f, maxWidth = 53f) }
        vintage?.let { local.write(it.toString(), Face.BASKERVILLE_BOLD, 7f, ink, x = 0f, y = if (detail == null) 30f else 38f, maxWidth = 24f) }
        drawEmblem(local.scale(1.6f), accent, ink)
    }

    /** A paper cut along its top. */
    private fun cutOutline(r: RectF, cut: Cut): Path? {
        val top = mutableListOf<PointF>()
        when (cut) {
            Cut.STRAIGHT -> return null
            Cut.ARCHED -> {
                val rise = r.height() * 0.1f
                return path { p ->
                    p.moveTo(r.left, r.top + rise)
                    p.quadTo(r.centerX(), r.top - rise, r.right, r.top + rise)
                    p.lineTo(r.right, r.bottom)
                    p.lineTo(r.left, r.bottom)
                    p.close()
                }
            }
            Cut.NOTCHED -> {
                val bite = min(r.width(), r.height()) * 0.09f
                return path { p ->
                    // A quarter bitten out of each corner.
                    p.arcTo(circle(r.left, r.top, bite), 90f, -90f, true)
                    p.arcTo(circle(r.right, r.top, bite), 180f, -90f, false)
                    p.arcTo(circle(r.right, r.bottom, bite), 270f, -90f, false)
                    p.arcTo(circle(r.left, r.bottom, bite), 0f, -90f, false)
                    p.close()
                }
            }
            Cut.CRENELLATED -> {
                // A merlon in the middle, and as much wall as sky.
                val count = max(5, (r.width() / 9).toInt()) or 1
                val step = r.width() / (2 * count - 1)
                val depth = min(r.height() * 0.06f, step * 1.3f)
                for (index in 0 until count) {
                    val x = r.left + 2 * index * step
                    top += listOf(PointF(x, r.top), PointF(x + step, r.top))
                    if (index < count - 1) top += listOf(PointF(x + step, r.top + depth), PointF(x + 2 * step, r.top + depth))
                }
            }
            Cut.SCALLOPED -> {
                val count = max(5, (r.width() / 9).toInt())
                val step = r.width() / count
                for (index in 0..count * 8) {
                    top += PointF(r.left + index * step / 8, r.top + step * 0.36f * (1 - abs(sin(index * PI / 8)).toFloat()))
                }
            }
            Cut.TORN -> {
                val count = max(12, (r.width() / 1.6f).toInt())
                for (index in 0..count) {
                    val at = index.toFloat()
                    val rag = 0.5f + 0.28f * sin(at * 0.71f) + 0.16f * sin(at * 1.93f + 1) + 0.1f * sin(at * 4.7f + 2)
                    top += PointF(r.left + at * r.width() / count, r.top + r.height() * 0.035f * rag)
                }
            }
        }
        return path { p ->
            p.addLines(*top.toTypedArray(), PointF(r.right, r.bottom), PointF(r.left, r.bottom))
            p.close()
        }
    }

    private fun circle(x: Float, y: Float, radius: Float) = RectF(x - radius, y - radius, x + radius, y + radius)

    private fun outline(r: RectF): Path {
        if (silhouette == Silhouette.CLAVELIN && traits.shape == Shape.IRREGULAR) return path { p ->
            val top = r.top + r.height() * 0.18f
            val rise = r.width() * 0.245f
            p.moveTo(r.left, top)
            p.lineTo(r.centerX() - rise, top)
            p.cubicTo(
                r.centerX() - rise * 0.86f, r.top - r.height() * 0.06f, r.centerX() + rise * 0.86f, r.top - r.height() * 0.06f,
                r.centerX() + rise, top,
            )
            p.lineTo(r.right, top)
            val bend = r.height() * 0.05f
            p.lineTo(r.right, r.bottom - bend)
            p.quadTo(r.centerX(), r.bottom + bend, r.left, r.bottom - bend)
            p.close()
        }
        val cut = traits.cut
        return when (traits.shape) {
            Shape.SQUARE, Shape.LANDSCAPE, Shape.PORTRAIT -> cut?.let { cutOutline(r, it) } ?: path(r)
            Shape.OVAL -> oval(r)
            Shape.SHIELD, Shape.IRREGULAR -> {
                val shield = traits.shape == Shape.SHIELD
                if (!shield && cut != null && cut != Cut.STRAIGHT) return cutOutline(r, cut) ?: path(r)
                path { p ->
                    val top = r.top + r.height() * (if (shield) 0.08f else 0.24f)
                    p.moveTo(r.left, top)
                    p.quadTo(r.centerX(), 2 * r.top - top, r.right, top)
                    if (shield) {
                        p.lineTo(r.right, r.bottom - r.height() * 0.23f)
                        p.quadTo(r.right, r.bottom - 6, r.centerX(), r.bottom)
                        p.quadTo(r.left, r.bottom - 6, r.left, r.bottom - r.height() * 0.23f)
                    } else {
                        p.lineTo(r.right, r.bottom)
                        p.lineTo(r.left, r.bottom)
                    }
                    p.close()
                }
            }
        }
    }

    private fun drawEmblem(pen: LabelPen, colour: Ink, ink: Ink) {
        when (traits.emblem) {
            Emblem.NONE -> Unit
            Emblem.CASTLE -> pen.castle(0f, -7f, colour, Ink.of(traits.paper))
            Emblem.CREST -> pen.crest(0f, -8f, colour, 1.1f)
            Emblem.KEYS -> pen.keys(0f, 4f, colour, 0.7f)
            Emblem.GRAPES -> pen.grapes(0f, -6f, colour, 0.9f)
            Emblem.STARS -> for (i in -1..1) pen.star(i * 9f, 0f, if (i == 0) 6f else 3.5f, colour)
            Emblem.MOUNTAINS -> for (offset in listOf(0f, 3f, 5f)) {
                pen.stroke(path { p ->
                    p.addLines(
                        PointF(-19f, 3 + offset), PointF(-9f, -4 + offset), PointF(-6f, -2 + offset), PointF(-1f, -9 + offset),
                        PointF(8f, offset), PointF(12f, -3 + offset), PointF(19f, 4 + offset),
                    )
                }, colour, if (offset == 0f) 0.9f else 0.45f)
            }
            Emblem.SUN -> {
                val waves = traits.typeface == Typeface.GEOMETRIC_SANS
                pen.fill(oval(circle(0f, 0f, if (waves) 12f else 4f)), colour)
                if (waves) for (i in 0 until 4) {
                    val y = i * 2.4f + 3
                    pen.stroke(path { p ->
                        p.moveTo(-50f, y)
                        for (x in -50 until 50 step 20) p.cubicTo(x + 6f, y - 5, x + 14f, y + 5, x + 20f, y)
                    }, ink, 0.9f)
                } else for (i in 0 until 28) {
                    val angle = (i * PI / 14).toFloat()
                    val end = if (i % 2 == 0) 11f else 9f
                    pen.stroke(path { p -> p.moveTo(5 * cos(angle), 5 * sin(angle)); p.lineTo(end * cos(angle), end * sin(angle)) }, colour, 0.6f)
                }
            }
            Emblem.ILLUSTRATION -> {
                if (silhouette == Silhouette.TAPEREDROSE && traits.shape == Shape.OVAL) {
                    for (i in 0 until 8) pen.rotate(i * 45f).fill(oval(box(-3.2f, -11f, 6.4f, 9f)), if (i % 2 == 0) ink else colour)
                    pen.fill(oval(circle(0f, 0f, 2.5f)), colour)
                    return
                }
                for (side in listOf(-1f, 1f)) {
                    val leaf = pen.scale(side, 1f)
                    leaf.stroke(path { p -> p.moveTo(0f, 7f); p.lineTo(10f, -6f) }, colour, 0.6f)
                    for (i in 0 until 3) {
                        val x = i * 3f
                        val y = 7f - i * 4
                        leaf.fill(oval(box(x + 2, y - 2, 6f, 2.5f)), colour)
                        leaf.fill(oval(box(x, y - 6, 2.5f, 5f)), colour)
                    }
                }
            }
        }
    }

    companion object {
        /** The gold and the silver of a leaf, as inks: the photograph makes the gold one shine. */
        const val GOLD = 0xD6A552
        private const val SILVER = 0xC6C9CD

        private fun channels(rgb: Int) = listOf(rgb shr 16 and 255, rgb shr 8 and 255, rgb and 255)
        private fun isSilver(rgb: Int) = channels(rgb).let { channels -> channels.all { it > 115 && abs(it - channels[0]) < 22 } }

        /** How light a colour reads, from 0 to 255. */
        fun luma(rgb: Int): Int = channels(rgb).let { (r, g, b) -> (r * 299 + g * 587 + b * 114) / 1000 }
        private fun contrastingInk(rgb: Int) = if (luma(rgb) > 148) Ink.BLACK else Ink.WHITE
    }
}
