package com.polyforms.vinarium.shared.bottle

import android.graphics.Path
import android.graphics.PointF
import android.graphics.RectF
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.WineColor
import java.time.Year
import kotlin.math.absoluteValue

enum class BottleGlass {
    GREEN, OLIVE, BROWN, PINK, GOLD, AMBER;

    /** The glasshouses' tints. A drink that stops the light is kept in the darker one. */
    fun tint(drink: BottlePhotograph.Tint): BottlePhotograph.Tint = when (this) {
        GREEN -> if (drink.green > 0.1f) DARK else BottlePhotograph.Tint(0.415f, 0.27f, 0.70f)
        BROWN -> if (drink.green > 0.1f) DARK else BottlePhotograph.Tint(0.27f, 0.44f, 1.1f)
        OLIVE -> BottlePhotograph.Tint(0.235f, 0.225f, 0.66f)
        PINK, GOLD, AMBER -> ScannedBottle.CLEAR_GLASS
    }

    private companion object {
        val DARK = BottlePhotograph.Tint(0.60f, 0.36f, 0.74f)
    }
}

/** The bottles a wine nobody photographed is drawn in, in the 100 × 300 drawing space. */
enum class BottleShape(
    /** The real bottle this one is photographed from. */
    val contour: BottleContour,
    val capsuleHeight: Float,
    /** The glass's edges where the label is: the cylinder a turning label wraps. */
    val barrelLeft: Float,
    val barrelRight: Float,
    private val paper: FloatArray,
) {
    BORDEAUX(BottleContour.BORDEAUX, 62f, 14f, 86f, floatArrayOf(15.5f, 146f, 69f, 108f)),
    BURGUNDY(BottleContour.BURGUNDY, 60f, 10f, 90f, floatArrayOf(12f, 180f, 76f, 92f)),
    CHAMPAGNE(BottleContour.CHAMPAGNE, 112f, 10f, 90f, floatArrayOf(12f, 186f, 76f, 90f)),
    PROVENCE(BottleContour.PROVENCE, 62f, 19f, 81f, floatArrayOf(23f, 164f, 54f, 66f)),
    FLUTE(BottleContour.FLUTE, 60f, 16.6f, 83.4f, floatArrayOf(17.5f, 190f, 65f, 86f)),
    WHISKY(BottleContour.WHISKY, 34f, 4.8f, 95.2f, floatArrayOf(9f, 142f, 82f, 106f));

    val path: Path get() = contour.path(50f, 8f, 294f)

    /** Where the paper label sits. */
    val label: RectF get() = box(paper[0], paper[1], paper[2], paper[3])

    /** The paper round the glass: it stops short of the rim, where it would only be a line. */
    val wrap: BottlePhotograph.Wrap get() = BottlePhotograph.Wrap.facing((barrelRight - barrelLeft) / 2, paper[2], 0.92f)
}

/** What a bottle looks like, before its words: everything its picture depends on. */
data class BottleStyle(
    val shape: BottleShape,
    val glass: BottleGlass,
    val capsule: Capsule,
    val look: LabelLook,
    /** What the bottle holds, by the light it stops. */
    val drink: BottlePhotograph.Tint = tint(BeverageType.WINE, null, WineColor.RED, LabelFamily.CHATEAU),
    /** What a drink that is not wine is, written on its label. */
    val kind: String? = null,
    val template: BeverageArtwork.Bottle? = null,
    val scan: ScannedBottle? = null,
) {
    val canvasWidth: Float get() = scan?.geometry?.width ?: if (template == null) 100f else 160f

    /** The middle of the label: a home card frames the bottle on it. */
    val labelCenter: PointF
        get() {
            val label = scan?.label ?: shape.label
            if (scan == null && template != null) return PointF(canvasWidth / 2, template.paper.top + template.paper.height / 2)
            return PointF(label.centerX(), label.centerY())
        }

    /** Width of the actual glass and position of its foot, without the transparent margins. */
    val outline: RectF
        get() {
            scan?.let { return it.geometry.bounds }
            if (template == null) return RectF().also { shape.path.computeBounds(it, true) }
            return RectF((canvasWidth - template.glassWidth) / 2, template.top, (canvasWidth + template.glassWidth) / 2, BottlePhotograph.Ready.BOTTOM)
        }

    /** The bottle of a wine nobody photographed, without its label. */
    val bottle: BottlePhotograph.Bottle
        get() {
            val contour = shape.contour
            val unit = 286 / contour.height
            return BottlePhotograph.Bottle(
                contour.id, glass.tint(drink), drink,
                BottlePhotograph.Closure.Foil((shape.capsuleHeight - 8) / unit, capsule.colour, capsule.metal, null),
                BottlePhotograph.Place(
                    100f, 8f, 294f, contour.radius * unit, contour.neck * unit,
                    8 + contour.shoulderStart * unit, 8 + contour.shoulderEnd * unit,
                ),
            )
        }

    companion object {
        private val AGEING = setOf(
            LabelFamily.CHATEAU, LabelFamily.BURGUNDY, LabelFamily.SOUTH, LabelFamily.SWEET, LabelFamily.ITALY, LabelFamily.RHONE,
            LabelFamily.SPAIN, LabelFamily.PORTUGAL,
        )

        /** Swift's `&*` and `&+` on 64 bits, so a wine wears the same label on both phones. */
        private fun pick(id: String): Long = id.codePoints().toArray().fold(0L) { sum, point -> sum * 31 + point }.absoluteValue

        /**
         * Region and subtype supply a stable fallback, independently of the paper: a close-up of the
         * label cannot change the shape of the glass.
         */
        fun of(
            id: String,
            beverageType: BeverageType,
            subtype: BeverageSubtype?,
            color: WineColor?,
            family: LabelFamily? = null,
            traits: LabelTraits? = null,
            vintage: Int? = null,
            year: Int = Year.now().value,
        ): BottleStyle {
            val pick = pick(id)
            val house = family ?: LabelFamily.guess(beverageType, subtype, color)
            val looks = LabelLook.looks(house)
            val aged = vintage != null && vintage <= year - 25
            val look = looks[(pick / 7 % looks.size).toInt()].copy(aged = aged && house in AGEING)
            val white = color == WineColor.WHITE
            val (shape, glass) = when (house) {
                LabelFamily.CHATEAU -> BottleShape.BORDEAUX to if (aged || pick % 4 == 0L) BottleGlass.BROWN else BottleGlass.GREEN
                LabelFamily.BURGUNDY, LabelFamily.LOIRE -> BottleShape.BURGUNDY to if (white) BottleGlass.OLIVE else BottleGlass.GREEN
                LabelFamily.CHAMPAGNE, LabelFamily.SPARKLING -> BottleShape.CHAMPAGNE to BottleGlass.GREEN
                LabelFamily.PROVENCE -> BottleShape.PROVENCE to BottleGlass.PINK
                LabelFamily.SOUTH, LabelFamily.ITALY, LabelFamily.RHONE -> BottleShape.BURGUNDY to BottleGlass.BROWN
                LabelFamily.ALSACE -> BottleShape.FLUTE to BottleGlass.GREEN
                LabelFamily.SWEET -> BottleShape.BORDEAUX to BottleGlass.GOLD
                LabelFamily.NATURAL -> BottleShape.BURGUNDY to BottleGlass.OLIVE
                LabelFamily.SPIRIT -> BottleShape.WHISKY to BottleGlass.AMBER
                LabelFamily.SPAIN -> BottleShape.BORDEAUX to BottleGlass.BROWN
                LabelFamily.PORTUGAL -> BottleShape.BORDEAUX to if (pick % 3 == 0L) BottleGlass.GREEN else BottleGlass.BROWN
                LabelFamily.GERMANY -> BottleShape.FLUTE to if (pick % 2 == 0L) BottleGlass.BROWN else BottleGlass.GREEN
                LabelFamily.NEW_WORLD -> BottleShape.BORDEAUX to if (white) BottleGlass.OLIVE else BottleGlass.GREEN
            }
            val style = BottleStyle(
                shape, glass, look.capsule, look, tint(beverageType, subtype, color, house),
                kind = if (beverageType == BeverageType.WINE) null else beverageType.kindLabel(subtype),
            )
            return when {
                traits != null -> style.copy(scan = ScannedBottle.of(traits, beverageType, subtype, color, house, style))
                beverageType != BeverageType.WINE ->
                    style.copy(template = BeverageArtwork.shipped?.bottles?.get(BeverageArtwork.key(beverageType, subtype)))
                else -> style
            }
        }

        private val SWEET = setOf(
            BeverageSubtype.SWEET, BeverageSubtype.LATE_HARVEST, BeverageSubtype.VIN_JAUNE, BeverageSubtype.FORTIFIED, BeverageSubtype.PORTO,
        )

        /** What a millimetre of the drink stops of red, green and blue light. */
        fun tint(type: BeverageType, subtype: BeverageSubtype?, color: WineColor?, family: LabelFamily): BottlePhotograph.Tint {
            val water = BottlePhotograph.Tint(0.0004f, 0.0001f, 0.0002f)
            val pale = BottlePhotograph.Tint(0.0010f, 0.0024f, 0.0105f)
            val golden = BottlePhotograph.Tint(0.0016f, 0.0085f, 0.040f)
            val red = BottlePhotograph.Tint(0.045f, 0.24f, 0.18f)
            return when (type) {
                BeverageType.WINE -> when (color) {
                    WineColor.ROSE -> BottlePhotograph.Tint(0.0010f, 0.0108f, 0.0135f)
                    WineColor.WHITE -> if (family == LabelFamily.SWEET || subtype in SWEET) golden else pale
                    WineColor.RED -> red
                    null -> if (family == LabelFamily.SWEET) golden else red
                }
                BeverageType.BEER -> when (subtype) {
                    BeverageSubtype.AMBER, BeverageSubtype.IPA, BeverageSubtype.TRIPLE -> BottlePhotograph.Tint(0.0045f, 0.0135f, 0.055f)
                    BeverageSubtype.STOUT, BeverageSubtype.BRUNE -> BottlePhotograph.Tint(0.09f, 0.2f, 0.3f)
                    else -> BottlePhotograph.Tint(0.0018f, 0.0065f, 0.03f)
                }
                BeverageType.SPIRIT -> when (subtype) {
                    BeverageSubtype.COGNAC -> BottlePhotograph.Tint(0.0036f, 0.0225f, 0.085f)
                    BeverageSubtype.ARMAGNAC -> BottlePhotograph.Tint(0.0075f, 0.044f, 0.16f)
                    BeverageSubtype.RUM -> BottlePhotograph.Tint(0.0045f, 0.023f, 0.085f)
                    BeverageSubtype.GIN, BeverageSubtype.VODKA, BeverageSubtype.EAU_DE_VIE -> water
                    BeverageSubtype.TEQUILA -> pale
                    BeverageSubtype.LIQUEUR -> BottlePhotograph.Tint(0.019f, 0.0118f, 0.056f)
                    else -> BottlePhotograph.Tint(0.003f, 0.0165f, 0.066f)
                }
                BeverageType.CIDER -> BottlePhotograph.Tint(0.0016f, 0.0075f, 0.034f)
                BeverageType.SAKE -> water
                BeverageType.OTHER -> BottlePhotograph.Tint(0.003f, 0.004f, 0.006f)
            }
        }
    }
}
