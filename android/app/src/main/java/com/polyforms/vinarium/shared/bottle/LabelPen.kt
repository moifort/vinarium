package com.polyforms.vinarium.shared.bottle

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PointF
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import com.polyforms.vinarium.shared.AppContext
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min

/** A colour of the drawings, written `0xRRGGBB` in the looks, with its opacity. */
@JvmInline
value class Ink(val argb: Int) {
    fun opacity(share: Float) = Ink(argb and 0xFFFFFF or ((argb ushr 24) * share).toInt().shl(24))

    companion object {
        val WHITE = Ink(Color.WHITE)
        val BLACK = Ink(Color.BLACK)
        val CLEAR = Ink(0)
        fun of(hex: Int) = Ink(hex or (0xFF shl 24))

        /** `hex` darkened by `factor`, the edge of a paper wrapping round the glass. */
        fun shade(hex: Int, factor: Float): Int {
            fun channel(shift: Int) = ((hex shr shift and 255) * factor).toInt().coerceIn(0, 255) shl shift
            return channel(16) or channel(8) or channel(0)
        }
    }
}

/**
 * The faces of the labels. iOS sets them in the system's own fonts, which only Apple ships: each
 * has a free one of the same drawing under `assets/fonts` (their names and licence: `OFL.txt`).
 */
enum class Face(private val file: String?, private val weight: Int = 400) {
    DIDOT("didot"), DIDOT_BOLD("didot_bold"), DIDOT_ITALIC("didot_italic"), DIDOT_BOLD_ITALIC("didot_bold_italic"),
    BASKERVILLE_SEMIBOLD("baskerville_semibold"), BASKERVILLE_BOLD("baskerville_bold"), BASKERVILLE_ITALIC("baskerville_italic"),
    SNELL_ROUNDHAND("script"), COPPERPLATE("copperplate"), COPPERPLATE_BOLD("copperplate_bold"),
    FUTURA_MEDIUM("futura_medium"), FUTURA_BOLD("futura_bold"), FUTURA_HEAVY("futura_heavy"),
    SYSTEM_REGULAR(null), SYSTEM_SEMIBOLD(null, 600), SYSTEM_BOLD(null, 700),
    BLACKLETTER("typewriter"), SLAB("slab"), HAND("hand"),
    OPTIMA("optima"), OPTIMA_BOLD("optima", 700),
    AVENIR_MEDIUM("avenir_medium"), AVENIR_HEAVY("avenir_heavy"), AVENIR_CONDENSED("avenir_condensed"),
    GILL_SANS("gill"), COCHIN_BOLD("cochin_bold"), COCHIN_ITALIC("cochin_italic"),
    GEORGIA("georgia"), GEORGIA_BOLD("georgia_bold"), GEORGIA_ITALIC("georgia_italic");

    val typeface: Typeface by lazy {
        val base = file?.let { Typeface.createFromAsset(AppContext.get().assets, "fonts/$it.ttf") } ?: Typeface.DEFAULT
        if (weight == 400) base else Typeface.create(base, weight, false)
    }

    companion object {
        /** A font by its PostScript name, the way the drinks' manifest writes it. */
        fun named(name: String): Face = when (name) {
            "Futura-Medium" -> FUTURA_MEDIUM
            "Baskerville-SemiBold" -> BASKERVILLE_SEMIBOLD
            "HoeflerText-Black" -> GEORGIA_BOLD
            "Rockwell-Bold" -> SLAB
            "Didot-Bold", "BodoniSvtyTwoITCTT-Bold" -> DIDOT_BOLD
            "Didot" -> DIDOT
            "AvenirNextCondensed-Heavy" -> AVENIR_CONDENSED
            "SnellRoundhand-Bold" -> SNELL_ROUNDHAND
            "Copperplate-Bold" -> COPPERPLATE_BOLD
            "AcademyEngravedLetPlain" -> COPPERPLATE
            else -> SYSTEM_SEMIBOLD
        }
    }
}

enum class Align { LEADING, CENTER, TRAILING }

// The words of SwiftUI's paths, so the drawings read as the iOS ones do.

fun path(build: (Path) -> Unit) = Path().also(build)
fun path(rect: RectF) = Path().apply { addRect(rect, Path.Direction.CW) }
fun oval(rect: RectF) = Path().apply { addOval(rect, Path.Direction.CW) }
fun rounded(rect: RectF, cornerRadius: Float) = Path().apply { addRoundRect(rect, cornerRadius, cornerRadius, Path.Direction.CW) }
fun box(x: Float, y: Float, width: Float, height: Float) = RectF(x, y, x + width, y + height)
fun RectF.inset(by: Float) = RectF(left + by, top + by, right - by, bottom - by)
fun Path.move(to: PointF) = moveTo(to.x, to.y)
fun Path.addLine(to: PointF) = lineTo(to.x, to.y)
fun Path.addQuadCurve(to: PointF, control: PointF) = quadTo(control.x, control.y, to.x, to.y)
fun Path.addCurve(to: PointF, control1: PointF, control2: PointF) = cubicTo(control1.x, control1.y, control2.x, control2.y, to.x, to.y)
fun Path.closeSubpath() = close()
fun Path.addLines(vararg points: PointF) = points.forEachIndexed { index, point -> if (index == 0) move(point) else addLine(point) }
fun Path.scaled(by: Float, x: Float, y: Float) = Path(this).apply { transform(Matrix().apply { setScale(by, by, x, y) }) }

/** A wavy line from `from` to `to` about `y`, a river at the foot of a Loire label. */
fun wave(from: Float, to: Float, y: Float, amplitude: Float, length: Float) = path { p ->
    p.moveTo(from, y)
    var x = from
    var up = true
    while (x < to) {
        p.quadTo(x + length / 4, y + (if (up) -amplitude else amplitude), x + length / 2, y)
        x += length / 2
        up = !up
    }
}

/**
 * The drawing tools the label families share, on a canvas in label units. A pen clipped, moved or
 * turned is another pen: the one it comes from draws on as before.
 */
class LabelPen private constructor(private val canvas: Canvas?, private val setting: List<(Canvas) -> Unit>) {
    constructor(canvas: Canvas) : this(canvas, emptyList())

    private fun set(step: (Canvas) -> Unit) = LabelPen(canvas, setting + step)
    fun clip(to: Path) = set { it.clipPath(to) }
    fun translate(x: Float, y: Float) = set { it.translate(x, y) }
    fun rotate(degrees: Float) = set { it.rotate(degrees) }
    fun scale(x: Float, y: Float = x) = set { it.scale(x, y) }
    fun concat(matrix: Matrix) = set { it.concat(matrix) }

    private inline fun draw(work: (Canvas) -> Unit) {
        val canvas = canvas ?: return
        val depth = canvas.save()
        setting.forEach { it(canvas) }
        work(canvas)
        canvas.restoreToCount(depth)
    }

    fun fill(path: Path, color: Ink) = draw { it.drawPath(path, paint(color)) }

    fun stroke(path: Path, color: Ink, width: Float) = draw {
        it.drawPath(path, paint(color).apply { style = Paint.Style.STROKE; strokeWidth = width })
    }

    /** A fill that goes from one colour to the next, evenly spaced between two points. */
    fun fill(path: Path, colors: List<Ink>, from: PointF, to: PointF) = draw {
        val shader = LinearGradient(from.x, from.y, to.x, to.y, IntArray(colors.size) { i -> colors[i].argb }, null, Shader.TileMode.CLAMP)
        it.drawPath(path, paint(Ink.BLACK).apply { this.shader = shader })
    }

    private fun paint(color: Ink) = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color.argb }

    /**
     * Paper over `bounds`, flat: the photograph lights it round the glass. An old vintage yellows
     * and foxes it.
     */
    fun paper(shape: Path, bounds: RectF, look: LabelLook) {
        fill(shape, Ink.of(look.paper))
        if (!look.aged) return
        val foxed = clip(shape)
        for ((dx, dy, radius) in stains) {
            foxed.fill(oval(box(bounds.left + dx - radius, bounds.top + dy - radius, radius * 2, radius * 2)), Ink.of(0x8A6A30).opacity(0.16f))
        }
        foxed.fill(shape, Ink.of(0xA07A30).opacity(0.08f))
    }

    fun paper(rect: RectF, look: LabelLook) = paper(path(rect), rect, look)

    private fun type(face: Face, size: Float, tracking: Float) =
        Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply {
            typeface = face.typeface
            textSize = size
            letterSpacing = if (size > 0) tracking / size else 0f
        }

    /** The width `text` takes, as `write` sets it. Measured large: small sizes round. */
    fun measure(text: String, face: Face, size: Float, tracking: Float = 0f): Float {
        val large = 100f / max(size, 0.01f)
        return type(face, 100f, tracking * large).measureText(text) / large
    }

    /** `text` on the baseline `y`, shrunk to `maxWidth` when it is wider. */
    fun write(
        text: String, face: Face, size: Float, color: Ink, tracking: Float = 0f, x: Float, y: Float,
        align: Align = Align.CENTER, maxWidth: Float? = null,
    ) {
        val wide = measure(text, face, size, tracking)
        val ratio = if (maxWidth != null && wide > maxWidth && wide > 0) max(0f, maxWidth) / wide else 1f
        if (ratio <= 0) return
        val left = when (align) {
            Align.LEADING -> x
            Align.CENTER -> x - wide * ratio / 2
            Align.TRAILING -> x - wide * ratio
        }
        draw { it.drawText(text, left, y, type(face, size * ratio, tracking * ratio).apply { this.color = color.argb }) }
    }

    /**
     * `text` broken into at most `lines` lines at the largest size between `from` and `to` that
     * holds it; past the smallest, its lines are evened out and shrink together.
     */
    fun wrap(text: String, face: Face, from: Float, to: Float, width: Float, lines: Int): Pair<List<String>, Float> =
        wrap(text.split(" ").filter { it.isNotEmpty() }.map { it to false }, face, from, to, width, lines, max((from - to) / 6, 0.2f))

    /** `wrap` in finer steps, a word of twelve letters or more allowed to break after its hyphens. */
    fun wrapBreaking(text: String, face: Face, from: Float, to: Float, width: Float, lines: Int): Pair<List<String>, Float> {
        val pieces = text.split(" ").filter { it.isNotEmpty() }.flatMap { word ->
            if (word.length < 12 || '-' !in word) listOf(word to false)
            else word.split(Regex("(?<=-)")).filter { it.isNotEmpty() }.mapIndexed { index, part -> part to (index > 0) }
        }
        return wrap(pieces, face, from, to, width, lines, max((from - to) / 12, 0.1f))
    }

    private fun wrap(
        pieces: List<Pair<String, Boolean>>, face: Face, from: Float, to: Float, width: Float, maxLines: Int, step: Float,
    ): Pair<List<String>, Float> {
        fun split(size: Float): List<String> {
            val lines = mutableListOf<String>()
            var current = ""
            for ((word, glued) in pieces) {
                val candidate = if (current.isEmpty()) word else current + (if (glued) "" else " ") + word
                if (current.isEmpty() || measure(candidate, face, size) <= width) current = candidate
                else {
                    lines += current
                    current = word
                }
            }
            if (current.isNotEmpty()) lines += current
            return lines
        }
        var size = from
        while (size >= to - 0.001f) {
            val lines = split(size)
            if (lines.size <= maxLines && lines.all { measure(it, face, size) <= width + 0.001f }) return lines to size
            size -= step
        }
        return evened(pieces, face, to, width, maxLines)
    }

    /**
     * The first of `titles` that stays readable, set as `wrap` does, otherwise the last and
     * shortest. An article stays with the word after it.
     */
    fun wrap(titles: List<String>, face: Face, from: Float, to: Float, width: Float, lines: Int): Triple<List<String>, Float, String> {
        for (title in titles) {
            // A no-break space holds the article to its word; it is drawn as a space.
            val words = title.split(" ").filter { it.isNotEmpty() }
            val tied = buildString {
                words.forEachIndexed { index, word ->
                    append(word)
                    if (index < words.lastIndex) append(if (word.lowercase() in articles) '\u00A0' else ' ')
                }
            }
            for (text in listOf(tied, title)) {
                val (found, size) = wrap(text, face, from, to, width, lines)
                if (size >= to * 0.6f) return Triple(found, size, title)
            }
        }
        val title = titles.lastOrNull().orEmpty()
        val (found, size) = wrap(title, face, from, to, width, lines)
        return Triple(found, size, title)
    }

    /**
     * `pieces` on at most `lines` lines, broken where the widest is the narrowest it can be, at the
     * size that fits it. A glued piece follows the one before without a space. `tracking` is a
     * share of the size.
     */
    fun evened(pieces: List<Pair<String, Boolean>>, face: Face, size: Float, width: Float, lines: Int, tracking: Float = 0f): Pair<List<String>, Float> {
        val widths = HashMap<String, Float>()
        val known = HashMap<Pair<Int, Int>, Pair<List<String>, Float>>()
        fun best(start: Int, left: Int): Pair<List<String>, Float> {
            if (start >= pieces.size) return emptyList<String>() to 0f
            known[start to left]?.let { return it }
            var found: Pair<List<String>, Float>? = null
            var line = ""
            for (end in start until pieces.size) {
                line += (if (line.isEmpty() || pieces[end].second) "" else " ") + pieces[end].first
                if (left <= 1 && end != pieces.lastIndex) continue
                val rest = best(end + 1, left - 1)
                val widest = max(widths.getOrPut(line) { measure(line, face, size, tracking * size) }, rest.second)
                if (widest < (found?.second ?: Float.POSITIVE_INFINITY)) found = (listOf(line) + rest.first) to widest
            }
            return (found ?: (emptyList<String>() to 0f)).also { known[start to left] = it }
        }
        val (broken, widest) = best(0, lines)
        return broken to if (widest > width) size * width / widest else size
    }

    /**
     * Lays `blocks` out between `top` and `bottom`, centred in that room, and shrinks them together
     * when they are taller than it.
     */
    fun stack(blocks: List<LabelBlock?>, x: Float, top: Float, bottom: Float, maxWidth: Float, align: Align = Align.CENTER) {
        val shown = blocks.filterNotNull()
        val room = bottom - top
        var total = 0f
        shown.forEachIndexed { index, block -> total += (if (index > 0) block.gap else 0f) + block.height }
        if (total <= 0) return
        val k = min(1f, room / total)
        var y = top + (room - total * k) / 2
        shown.forEachIndexed { index, block ->
            if (index > 0) y += block.gap * k
            val height = block.height * k
            when (val kind = block.kind) {
                is LabelBlock.Kind.Rule -> {
                    val left = when (align) { Align.LEADING -> x; Align.CENTER -> x - kind.width / 2; Align.TRAILING -> x - kind.width }
                    fill(path(box(left, y, kind.width, height)), kind.color)
                }
                is LabelBlock.Kind.Diamond -> {
                    val shift = when (align) { Align.LEADING -> kind.radius * k; Align.CENTER -> 0f; Align.TRAILING -> -kind.radius * k }
                    diamond(x + shift, y + height / 2, kind.radius * k, kind.color)
                }
                is LabelBlock.Kind.Text -> {
                    block.band?.let { fill(path(box(it.x, y - it.pad * k, it.width, height + 2 * it.pad * k)), it.color) }
                    val size = kind.size * k
                    val width = block.maxWidth ?: maxWidth
                    val first = kind.lines.firstOrNull()
                    if (block.boxed != null && first != null) {
                        val w = min(measure(first, kind.face, size, block.tracking * k), width)
                        stroke(path(box(x - w / 2 - 1.8f * k, y - 1.2f * k, w + 3.6f * k, height + 2.4f * k)), block.boxed, 0.35f)
                    }
                    kind.lines.forEachIndexed { row, line ->
                        write(
                            line, kind.face, size, kind.color, tracking = block.tracking * k,
                            x = x, y = y + LabelBlock.CAP * size + row * size * block.leading, align = align, maxWidth = width,
                        )
                    }
                }
            }
            y += height
        }
    }

    /**
     * A frieze of azulejos `rows` tiles deep across the label `r`, painted straight on the paper so
     * the tiles take its colour and the curve of the glass.
     */
    fun azulejos(r: RectF, top: Float, rows: Int, side: Float, blue: Ink) {
        val tiles = clip(path(box(r.left, top, r.width(), rows * side)))
        val columns = ceil(r.width() / side).toInt()
        for (row in 0 until rows) for (i in 0 until columns) {
            val x = r.left + i * side
            val y = top + row * side
            val mx = x + side / 2
            val my = y + side / 2
            tiles.stroke(path(box(x, y, side, side)), blue.opacity(0.5f), 0.2f)
            tiles.diamond(mx, my, side * 0.2f, blue)
            for ((dx, dy) in listOf(0f to -1f, 1f to 0f, 0f to 1f, -1f to 0f)) {
                tiles.fill(oval(box(mx + dx * side * 0.3f - side * 0.07f, my + dy * side * 0.3f - side * 0.07f, side * 0.14f, side * 0.14f)), blue)
            }
        }
        for (row in 0..rows) for (i in 0..columns) {
            tiles.fill(oval(box(r.left + i * side - side * 0.2f, top + row * side - side * 0.2f, side * 0.4f, side * 0.4f)), blue)
        }
    }

    /** A four-pointed star. */
    fun star(x: Float, y: Float, radius: Float, color: Ink) {
        val k = radius * 0.28f
        fill(path { p ->
            p.addLines(
                PointF(x, y - radius), PointF(x + k, y - k), PointF(x + radius, y), PointF(x + k, y + k),
                PointF(x, y + radius), PointF(x - k, y + k), PointF(x - radius, y), PointF(x - k, y - k),
            )
            p.close()
        }, color)
    }

    fun diamond(x: Float, y: Float, radius: Float, color: Ink) = fill(path { p ->
        p.addLines(PointF(x, y - radius), PointF(x + radius, y), PointF(x, y + radius), PointF(x - radius, y))
        p.close()
    }, color)

    /** The crossed keys under the tiara, the arms of Châteauneuf-du-Pape, centred on (cx, y). */
    fun keys(cx: Float, y: Float, ink: Ink, scale: Float) {
        val c = translate(cx, y).scale(scale)
        for (angle in listOf(-32f, 32f)) {
            val key = c.rotate(angle)
            key.stroke(oval(box(-2f, -9.2f, 4f, 4f)), ink, 0.7f)
            for (part in listOf(box(-0.45f, -5.2f, 0.9f, 12.4f), box(0.45f, 4.6f, 2.2f, 1f), box(0.45f, 6.3f, 1.6f, 0.9f))) key.fill(path(part), ink)
        }
        c.fill(path { p -> p.moveTo(-3.6f, -10f); p.quadTo(0f, -17.5f, 3.6f, -10f); p.close() }, ink)
        for (part in listOf(box(-4f, -10f, 8f, 0.9f), box(-0.3f, -19.5f, 0.6f, 3f), box(-1.1f, -18.6f, 2.2f, 0.6f))) c.fill(path(part), ink)
    }

    /** A bunch of grapes under a leaf, hanging from (cx, y). */
    fun grapes(cx: Float, y: Float, ink: Ink, scale: Float) {
        val c = translate(cx, y).scale(scale)
        c.stroke(path { p -> p.moveTo(0f, 0f); p.quadTo(0.6f, 1.6f, 0f, 3f) }, ink, 0.5f)
        c.fill(path { p -> p.moveTo(0f, 1f); p.quadTo(3.4f, -1.2f, 5.2f, 1.4f); p.quadTo(2.6f, 2.6f, 0f, 1f); p.close() }, ink)
        listOf(4, 3, 2, 1).forEachIndexed { row, count ->
            for (i in 0 until count) c.fill(oval(box((i - (count - 1) / 2f) * 2.5f - 1.2f, 3.6f + row * 2.2f, 2.4f, 2.4f)), ink)
        }
    }

    /** The château drawn at the head of a Bordeaux label: a keep between two towers. */
    fun castle(cx: Float, y: Float, ink: Ink, paper: Ink) {
        val c = translate(cx - 13, y)
        val shade = ink.opacity(0.8f)
        // One shape, so its overlaps do not show through the opacity.
        val walls = Path()
        val parts = listOf(
            path(box(3f, 8f, 20f, 6f)), path(box(10f, 3f, 6f, 11f)), path(box(3f, 5f, 3.5f, 9f)), path(box(19.5f, 5f, 3.5f, 9f)),
            path(box(0f, 14f, 26f, 0.5f)),
        ) + listOf(floatArrayOf(9.5f, 3.2f, 13f, 0f, 16.5f, 3.2f), floatArrayOf(2.6f, 5.2f, 4.75f, 2.2f, 6.9f, 5.2f), floatArrayOf(19.1f, 5.2f, 21.25f, 2.2f, 23.4f, 5.2f))
            .map { roof -> path { p -> p.moveTo(roof[0], roof[1]); p.lineTo(roof[2], roof[3]); p.lineTo(roof[4], roof[5]); p.close() } }
        parts.forEach { walls.op(it, Path.Op.UNION) }
        c.fill(walls, shade)
        c.fill(path(box(12.2f, 9f, 1.6f, 5f)), paper.opacity(0.56f))
    }

    /** A crowned shield with a chevron. */
    fun crest(cx: Float, y: Float, ink: Ink, scale: Float) {
        val c = translate(cx - 5 * scale, y).scale(scale)
        c.fill(path { p -> p.addLines(PointF(1f, 3f), PointF(3f, 0f), PointF(5f, 2.4f), PointF(7f, 0f), PointF(9f, 3f)); p.close() }, ink)
        c.stroke(path { p ->
            p.addLines(PointF(0f, 4f), PointF(10f, 4f), PointF(10f, 9f))
            p.quadTo(10f, 13f, 5f, 15f)
            p.quadTo(0f, 13f, 0f, 9f)
            p.close()
        }, ink, 0.7f)
        c.stroke(path { p -> p.addLines(PointF(1.5f, 6.5f), PointF(5f, 9.5f), PointF(8.5f, 6.5f)) }, ink, 0.6f)
    }

    private companion object {
        val articles = setOf("la", "le", "les", "l’", "de", "du", "des", "et", "en", "à", "of", "the", "del", "della", "di", "el")
        val stains = listOf(
            Triple(8f, 14f, 2.4f), Triple(50f, 22f, 1.6f), Triple(12f, 90f, 3f), Triple(46f, 84f, 2f), Triple(30f, 100f, 1.4f), Triple(54f, 60f, 1.2f),
        )
    }
}

/** A band of colour behind a text, as wide as the paper. */
class Band(val color: Ink, val x: Float, val width: Float, val pad: Float)

/** One piece of a label's text stack: lines of type, a rule or a diamond, and the room left above it. */
class LabelBlock(
    val kind: Kind,
    val tracking: Float = 0f,
    val leading: Float = 1.1f,
    val gap: Float = 0f,
    val maxWidth: Float? = null,
    val band: Band? = null,
    /** A frame drawn round the text, the way a Prädikat is boxed. */
    val boxed: Ink? = null,
) {
    sealed interface Kind {
        class Text(val lines: List<String>, val face: Face, val size: Float, val color: Ink) : Kind
        class Rule(val width: Float, val height: Float, val color: Ink) : Kind
        class Diamond(val radius: Float, val color: Ink) : Kind
    }

    /** The height the block takes, from the cap of its first line to the foot of its last, descenders included. */
    val height: Float
        get() = when (kind) {
            is Kind.Text -> {
                val descends = if (kind.lines.lastOrNull()?.any { it in "gjpqyQ,;" } == true) 0.2f * kind.size else 0f
                CAP * kind.size + (kind.lines.size - 1) * kind.size * leading + descends
            }
            is Kind.Rule -> kind.height
            is Kind.Diamond -> kind.radius * 2
        }

    companion object {
        /** How tall the cap of a face is, in ems. */
        const val CAP = 0.72f

        fun text(
            wrapped: Pair<List<String>, Float>, face: Face, color: Ink, tracking: Float = 0f, leading: Float = 1.1f, gap: Float = 0f,
            maxWidth: Float? = null, band: Band? = null, boxed: Ink? = null,
        ) = LabelBlock(Kind.Text(wrapped.first, face, wrapped.second, color), tracking, leading, gap, maxWidth, band, boxed)

        fun line(
            text: String, face: Face, size: Float, color: Ink, tracking: Float = 0f, gap: Float = 0f, maxWidth: Float? = null,
            band: Band? = null, boxed: Ink? = null,
        ) = text(listOf(text) to size, face, color, tracking = tracking, gap = gap, maxWidth = maxWidth, band = band, boxed = boxed)

        fun rule(width: Float, height: Float, color: Ink, gap: Float = 0f) = LabelBlock(Kind.Rule(width, height, color), gap = gap)
        fun diamond(radius: Float, color: Ink, gap: Float = 0f) = LabelBlock(Kind.Diamond(radius, color), gap = gap)
    }
}
