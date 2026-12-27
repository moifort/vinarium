package com.polyforms.vinarium.shared.bottle

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.RectF
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import kotlinx.serialization.Serializable
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Everything a bottle's photograph is taken from: its glass and its papers, already drawn flat. */
class BottleShot(
    private val subject: BottlePhotograph.Subject,
    private val papers: List<BottlePhotograph.Paper>,
    /** What is moulded in the glass, over the whole drawing. */
    private val relief: Bitmap?,
    /** Pixels in a unit of the drawing. */
    private val density: Float,
) {
    fun develop(): Bitmap? = BottlePhotograph.picture(subject, papers, relief, density)

    companion object {
        /** Draws a paper laid flat, a little finer than the picture it goes in. */
        fun flat(width: Float, height: Float, density: Float, draw: (LabelPen) -> Unit): Bitmap? {
            val scale = density * 1.35f
            val w = (width * scale).roundToInt()
            val h = (height * scale).roundToInt()
            if (w <= 0 || h <= 0) return null
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            draw(LabelPen(Canvas(bitmap)).scale(w / width, h / height))
            return bitmap
        }

        fun of(style: BottleStyle, text: LabelText, legible: Boolean, density: Float): BottleShot {
            style.scan?.let { return it.shot(text, legible, density) }
            style.template?.let { return it.shot(text, density) }
            val shape = style.shape
            val look = style.look
            val wrap = shape.wrap
            val sheet = box(0f, 0f, wrap.length, shape.label.height())
            val paper = flat(sheet.width(), sheet.height(), density) { pen ->
                if (legible) LegibleLabels.draw(look, text, sheet, pen) else FineLabels.draw(look, text, sheet, pen)
            }
            val gilt = BottlePhotograph.gold(listOf(look.accent, look.ink, look.mark))
            return BottleShot(
                style.bottle, listOfNotNull(paper?.let { BottlePhotograph.Paper(it, shape.label, wrap, gilt) }), null, density,
            )
        }
    }
}

/**
 * The non-wine catalogue, shared with iOS (`Resources/BeverageArtwork`). Each drink is a photograph
 * of its bottle and of its label without a word; the app writes the actual name and localized kind
 * on it.
 */
@Serializable
class BeverageArtwork(val landscapes: Map<String, Landscape>, val bottles: Map<String, Bottle>) {
    @Serializable
    data class Landscape(val file: String, val sky: String, val ground: String)

    /** Measurements in the 160 × 300 drawing space. */
    @Serializable
    data class Bottle(
        val file: String,
        /** The outline it was photographed from (`BottleGlassware`). */
        val model: String,
        val top: Float,
        val glassWidth: Float,
        /** The dot beside the origin; null keeps the drink's own tint. */
        val swatch: String? = null,
        val paper: Paper,
        val name: Name,
        val kind: Kind,
    ) {
        /** Its width face on, the glass it turns round and the angle it covers on each side, absent on a flat face. */
        @Serializable
        data class Paper(val top: Float, val height: Float, val width: Float, val radius: Float? = null, val reach: Float? = null)

        /**
         * The room left for the name, broken on as many lines as fit. Sizes and heights are shares
         * of the paper's height, `tracking` and `leading` of the size, `width` of the paper laid flat.
         */
        @Serializable
        data class Name(
            val font: String, val ink: String, val size: Float, val tracking: Float, val gilt: Boolean, val from: Float, val to: Float,
            val width: Float, val capitals: Boolean, val leading: Float,
        )

        /** `y` is its baseline, `width` the room it has when a cartouche holds it. */
        @Serializable
        data class Kind(
            val font: String, val ink: String, val size: Float, val tracking: Float, val gilt: Boolean, val y: Float, val width: Float? = null,
        )

        fun shot(text: LabelText, density: Float): BottleShot {
            val wrap = if (paper.radius != null && paper.reach != null) BottlePhotograph.Wrap(paper.radius, paper.reach) else null
            val sheet = box(0f, 0f, wrap?.length ?: paper.width, paper.height)
            val words = BottleShot.flat(sheet.width(), sheet.height(), density) { write(text, sheet, it) }
            val rect = box(80 - paper.width / 2, paper.top, paper.width, paper.height)
            val gilt = if (name.gilt) name.ink else if (kind.gilt) kind.ink else null
            return BottleShot(
                BottlePhotograph.Ready(file, model, top),
                listOfNotNull(words?.let { BottlePhotograph.Paper(it, rect, wrap, gilt?.let(::artworkColor), BottlePhotograph.Matter.PRINT) }),
                null, density,
            )
        }

        /** The name on its lines, as large as its room allows, and the kind of drink on its own. */
        private fun write(text: LabelText, sheet: RectF, pen: LabelPen) {
            val face = Face.named(name.font)
            val title = if (name.capitals) text.name.uppercase() else text.name
            val words = title.split(" ").filter { it.isNotEmpty() }.map { it to false }
            val room = (name.to - name.from) * sheet.height() * 1.02f
            val width = name.width * sheet.width()
            var size = name.size * sheet.height()
            var lines = listOf(title)
            // Each number of lines, evenly long, and the largest size it holds at.
            val ways = (1..min(4, max(1, words.size))).map { count ->
                val (broken, held) = pen.evened(words, face, size, width, count, name.tracking)
                broken to min(held, room / count / name.leading)
            }
            while (size > 1) {
                // The fewest lines that hold at this size.
                val fitting = ways.firstOrNull { it.second >= size }
                if (fitting != null) {
                    lines = fitting.first
                    break
                }
                size *= 0.965f
            }
            val step = size * name.leading
            val middle = sheet.top + (name.from + name.to) / 2 * sheet.height()
            lines.forEachIndexed { index, line ->
                pen.write(
                    line, face, size, Ink.of(artworkColor(name.ink)), tracking = name.tracking * size, x = sheet.centerX(),
                    y = middle + (index - (lines.size - 1) / 2f) * step + size * 0.345f, maxWidth = width,
                )
            }
            text.kind?.let { mention ->
                val small = kind.size * sheet.height()
                pen.write(
                    mention.uppercase(), Face.named(kind.font), small, Ink.of(artworkColor(kind.ink)), tracking = kind.tracking * small,
                    x = sheet.centerX(), y = sheet.top + kind.y * sheet.height(),
                    maxWidth = kind.width?.let { it * sheet.width() } ?: max(width, paper.width * 0.8f),
                )
            }
        }
    }

    companion object {
        val shipped: BeverageArtwork? by lazy { ArtworkFiles.decoded("beverage-artwork.json") }

        /**
         * A single key for the home, detail and thumbnails, including older rows with a missing
         * subtype. Never pick a template from a different family.
         */
        fun key(type: BeverageType, subtype: BeverageSubtype?): String = when (type) {
            BeverageType.BEER, BeverageType.SPIRIT -> {
                val kind = subtype?.takeIf { it in BeverageSubtype.allowed(type) } ?: BeverageSubtype.OTHER
                "${type.id}-${kind.id}"
            }
            else -> type.id
        }
    }
}

/** A colour of the bundled catalogues, `#RRGGBB`. */
fun artworkColor(hex: String): Int = hex.removePrefix("#").toIntOrNull(16) ?: 0
