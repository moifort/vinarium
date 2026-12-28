package com.polyforms.vinarium.shared.bottle

import android.graphics.RectF
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.LabelTraits.Closure
import com.polyforms.vinarium.shared.bottle.LabelTraits.Shape
import com.polyforms.vinarium.shared.bottle.LabelTraits.Silhouette
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min

/**
 * The bottle a single photo showed (`ScannedBottle.swift`): the glassmaker's outline it matches,
 * bent to the proportions, the colours and the closure observed, its own label on it.
 */
data class ScannedBottle(
    val traits: LabelTraits,
    val silhouette: Silhouette,
    val closure: Closure,
    val glass: Int,
    /** What fills it, whatever the photo shows of its colour. */
    val usualDrink: BottlePhotograph.Tint,
    val cap: Int,
    /** A sake's name runs down its narrow label. */
    val isVertical: Boolean,
    val geometry: Geometry,
) {
    /**
     * Only dimensions take part in the style's key. Values in the design's 300-unit coordinate
     * system; each observation can be absent, even when the shape itself is reliable.
     */
    data class Geometry(
        val silhouette: Silhouette,
        /** Null for a silhouette without a measured model, such as a decanter or a flask. */
        val contour: BottleContour?,
        val radius: Float,
        val neck: Float,
        val top: Float,
        val shoulderStart: Float,
        val shoulderEnd: Float,
    ) {
        val width: Float get() = max(100f, radius * 2 + 12)
        val bounds: RectF get() = RectF(width / 2 - radius, top, width / 2 + radius, 296f)

        val labelTop: Float
            get() = when {
                // On the round face of the flask, not under its widest point.
                contour == BottleContour.BASQUAISE -> shoulderStart + 46
                // The paper of a waisted bottle sits on its bust, above the waist.
                silhouette == Silhouette.PROVENCE && contour != null -> shoulderEnd - 6
                silhouette == Silhouette.DECANTER -> shoulderStart + 0.55f * (shoulderEnd - shoulderStart)
                silhouette == Silhouette.BOURBON -> shoulderStart + 0.66f * (shoulderEnd - shoulderStart)
                silhouette == Silhouette.PROVENCE -> 197f
                else -> shoulderEnd + 2
            }

        val labelBottom: Float
            get() = when {
                contour == BottleContour.BASQUAISE -> shoulderEnd + 29
                silhouette == Silhouette.PROVENCE && contour != null -> shoulderEnd + 74
                silhouette == Silhouette.TAPEREDROSE -> 248f
                silhouette == Silhouette.DECANTER -> 253f
                else -> 275f
            }

        val labelRadius: Float
            get() = radius * when {
                silhouette == Silhouette.DECANTER -> 0.69f
                silhouette == Silhouette.PROVENCE -> if (contour == null) 0.69f else 0.88f
                silhouette == Silhouette.PORT && contour != null -> 0.92f
                contour == BottleContour.BASQUAISE -> 0.72f
                contour != null && silhouette in setOf(Silhouette.STEINIE, Silhouette.APOTHECARY, Silhouette.RUM) -> 0.99f
                silhouette in setOf(Silhouette.ANTIQUE, Silhouette.RUM, Silhouette.TEQUILA) -> 0.81f
                silhouette in setOf(Silhouette.TAPEREDROSE, Silhouette.PRESTIGE, Silhouette.STEINIE, Silhouette.APOTHECARY) -> 0.9f
                silhouette == Silhouette.BOURBON -> 0.92f
                silhouette == Silhouette.SWINGTOP -> 0.95f
                else -> 0.99f
            }

        companion object {
            fun of(silhouette: Silhouette, traits: LabelTraits, contour: BottleContour?): Geometry {
                if (contour != null) return measured(silhouette, traits, contour)
                val model = models[silhouette] ?: floatArrayOf(38f, 10.5f, 8f, 84f, 114f)
                val top = model[2]
                val unit = (296 - top) / 100
                val radius = min(102f, max(23f, traits.bodyWidth?.let { it * unit / 2 } ?: model[0]))
                val neck = min(radius * 0.52f, max(7f, traits.neckWidth?.let { it * unit / 2 } ?: model[1]))
                val start = traits.shoulderStart?.let { top + it * unit } ?: model[3]
                val end = traits.shoulderEnd?.let { top + it * unit } ?: model[4]
                // A single visible landmark can move without reversing the shoulder.
                val low = top + 29
                val high = if (silhouette == Silhouette.PROVENCE) 153f else 207f
                val limit = if (traits.shoulderEnd == null) high else min(high, max(low + 14, end))
                val shoulderStart = max(low, min(start, limit - 14))
                return Geometry(silhouette, null, radius, neck, top, shoulderStart, max(shoulderStart + 14, min(high, end)))
            }

            private fun measured(silhouette: Silhouette, traits: LabelTraits, contour: BottleContour): Geometry {
                val mouth = contour.mouth
                val unit = (296 - mouth) / contour.height
                val percent = (296 - mouth) / 100
                val body = min(102f, max(23f, traits.bodyWidth?.let { it * percent / 2 } ?: (contour.radius * unit)))
                // A neck read on a photo is a few pixels wide: it stays near the real bottle's,
                // which is always 28 to 32 mm across.
                val real = body * contour.neck / contour.radius
                val throat = traits.neckWidth?.let { it * percent / 2 } ?: real
                val from = mouth + contour.shoulderStart * unit
                val to = mouth + contour.shoulderEnd * unit
                fun near(value: Int?, model: Float) = min(model + 18, max(model - 18, value?.let { mouth + it * percent } ?: model))
                val start = near(traits.shoulderStart, from)
                return Geometry(
                    silhouette, contour, body, min(real * 1.12f, max(real * 0.9f, throat)), mouth, start,
                    max(start + min(20f, to - from), near(traits.shoulderEnd, to)),
                )
            }

            /** Radius, neck, top, shoulder start and end of the silhouettes nobody measured. */
            private val models = mapOf(
                Silhouette.TAPEREDROSE to floatArrayOf(56f, 15f, 7f, 103f, 183f),
                Silhouette.PRESTIGE to floatArrayOf(52f, 13f, 9f, 70f, 169f),
                Silhouette.ANTIQUE to floatArrayOf(48f, 12f, 14f, 82f, 142f),
                Silhouette.DECANTER to floatArrayOf(96f, 22f, 8f, 88f, 194f),
                Silhouette.BOURBON to floatArrayOf(92f, 23f, 8f, 105f, 183f),
                Silhouette.MALT to floatArrayOf(53f, 14f, 19f, 104f, 151f),
                Silhouette.TEQUILA to floatArrayOf(67f, 15f, 14f, 119f, 205f),
                Silhouette.FACETED to floatArrayOf(69f, 20f, 22f, 83f, 117f),
                Silhouette.STUBBY to floatArrayOf(49f, 15f, 54f, 91f, 131f),
                Silhouette.SWINGTOP to floatArrayOf(45f, 16f, 6f, 122f, 171f),
                Silhouette.TRAPPIST to floatArrayOf(50f, 15f, 13f, 81f, 157f),
            )
        }
    }

    /**
     * Where the paper sits. Percentages are measured in the visible bottle, excluding the canvas
     * margins; even valid ones are kept to the usable part of this model.
     */
    val label: RectF
        get() {
            val g = geometry
            val collar = traits.neckLabel == true
            val top = if (collar) g.top + 13 else g.labelTop
            val bottom = if (collar) g.shoulderStart else g.labelBottom
            val room = max(1f, bottom - top)
            val radius = if (collar) g.neck * (if (silhouette == Silhouette.SWINGTOP) 1.28f else 0.96f) else g.labelRadius
            val usual = when {
                silhouette == Silhouette.DECANTER && traits.shape == Shape.OVAL -> 0.39f
                silhouette == Silhouette.TAPEREDROSE && traits.shape == Shape.OVAL -> 0.43f
                traits.shape == Shape.PORTRAIT -> 0.9f
                traits.shape == Shape.OVAL -> 0.8f
                else -> 0.98f
            }
            val ratio = traits.labelWidth?.let { it / 100f } ?: usual
            val width = min(radius * 2, (if (collar) radius else g.radius) * 2 * ratio)
            val ideal = when (traits.shape) {
                Shape.PORTRAIT -> max(86f, width * 1.18f)
                Shape.LANDSCAPE -> width * 0.7f
                Shape.SQUARE -> width
                Shape.OVAL, Shape.SHIELD, Shape.IRREGULAR -> width * 1.1f
            }
            val unit = (296 - g.top) / 100
            val height = min(room, traits.labelHeight?.let { it * unit } ?: ideal)
            val preferred = traits.labelTop?.let { g.top + it * unit } ?: (top + (room - height) / 2)
            val y = min(bottom - height, max(top, preferred))
            return box((g.width - width) / 2, y, width, height)
        }

    // Setting the shot (`ScannedBottleShot.swift`).

    fun shot(text: LabelText, legible: Boolean, density: Float): BottleShot {
        val g = geometry
        val rect = label
        val radius = labelTurn
        val wrap = if (isFlat) null else BottlePhotograph.Wrap.facing(radius, rect.width(), 0.985f)
        val sheet = box(0f, 0f, wrap?.length ?: rect.width(), rect.height())
        val drawing = ScannedLabel(this)
        val print = BottleShot.flat(sheet.width(), sheet.height(), density) { pen ->
            drawing.drawPaper(text, legible, sheet, if (isFlat) rect.width() else min(rect.width() * 1.06f, radius * 2.1f), pen)
        }
        val matter = if (traits.directPrint == true) BottlePhotograph.Matter.PRINT else BottlePhotograph.Matter.PAPER
        return BottleShot(
            BottlePhotograph.Bottle(
                model, glassTint, drinkTint, photographedClosure,
                BottlePhotograph.Place(g.width, g.top, 296f, g.radius, g.neck, g.shoulderStart, g.shoulderEnd),
            ),
            listOfNotNull(
                traits.neckBandColor?.let { neckBand(it, density) },
                print?.let { BottlePhotograph.Paper(it, rect, wrap, if (drawing.isGilded) ScannedLabel.GOLD else null, matter) },
            ),
            relief(text, rect, density), density,
        )
    }

    /**
     * The outline it is photographed from. A Champagne bottle was photographed dressed, its cork
     * and its wire under the foil; without one, its neck is bare.
     */
    private val model: String
        get() = when {
            (silhouette == Silhouette.CHAMPAGNE || geometry.contour == BottleContour.CHAMPAGNE) &&
                closure != Closure.FOIL && closure != Closure.CAPSULE -> "champagneBare"
            else -> geometry.contour?.id ?: silhouette.sheet
        }

    /** The label of a flask lies on a face, not round a barrel. */
    private val isFlat: Boolean
        get() = silhouette == Silhouette.BOURBON || geometry.contour == BottleContour.SQUARE || geometry.contour == BottleContour.BASQUAISE

    /** The radius the label turns round. */
    private val labelTurn: Float
        get() = max(
            when {
                traits.neckLabel == true -> geometry.neck
                silhouette == Silhouette.DECANTER -> geometry.radius
                else -> geometry.labelRadius
            },
            label.width() / 2,
        )

    /**
     * What a millimetre stops of each light for a glass seen on a photo, the two walls of a bottle
     * and what reflects inside taken together.
     */
    private val glassTint: BottlePhotograph.Tint
        get() {
            val seen = exposed(glass)
            fun stop(index: Int) = max(CLEAR_GLASS[index], -ln(max(0.004f, seen[index])) / 7.2f)
            return BottlePhotograph.Tint(stop(0), stop(1), stop(2))
        }

    /** The drink's colour is only read through a clear glass. */
    private val drinkTint: BottlePhotograph.Tint
        get() {
            val observed = traits.liquidColor
            if (observed == null || BottlePixels.light(glass).min() <= 0.4f) return usualDrink
            val across = 2 * (BottleGlassware.shipped?.bottles?.get(model)?.radius ?: 38f) * 0.9f
            val seen = exposed(observed)
            fun stop(index: Int) = -ln(min(0.999f, max(0.004f, seen[index]))) / across
            return BottlePhotograph.Tint(stop(0), stop(1), stop(2))
        }

    /** Millimetres down the neck of the model for a length of the drawing. */
    private fun millimetres(length: Float): Float {
        val shoulder = BottleGlassware.shipped?.bottles?.get(model)?.shoulder ?: return length
        val g = geometry
        val neck = g.shoulderStart - g.top
        if (length <= neck) return length * shoulder[0] / neck
        return shoulder[0] + (length - neck) * (shoulder[1] - shoulder[0]) / (g.shoulderEnd - g.shoulderStart)
    }

    private val photographedClosure: BottlePhotograph.Closure
        get() {
            val g = geometry
            val tall = 296 - g.top
            val observed = traits.capsuleHeight?.let { it * tall / 100 }
            fun length(usual: Float) = millimetres(min(g.shoulderStart - g.top - 5, max(18f, observed ?: usual)))
            val standard = when (silhouette) {
                Silhouette.CLAVELIN, Silhouette.TAPEREDROSE -> 68f
                Silhouette.FLUTE, Silhouette.ALSACE, Silhouette.MOSEL -> 60f
                else -> 46f
            }
            val usual = g.contour?.capsule(tall) ?: standard
            val channels = BottlePixels.light(cap)
            val light = ScannedLabel.luma(cap)
            // A gold foil is a mirror, a black one a lacquer.
            val metal = when {
                channels[0] > channels[1] && channels[1] > channels[2] && channels[0] - channels[2] > 0.25f -> 0.62f
                light < 45 -> 0.2f
                light > 190 -> 0.35f
                else -> 0.45f
            }
            val band = if (light > 190) BottlePhotograph.Band(2f, 3.2f, 0xC99A45) else null
            return when (closure) {
                Closure.FOIL -> BottlePhotograph.Closure.Foil(
                    millimetres(min(g.shoulderEnd - 4 - g.top, max(30f, observed ?: 104f))), cap, metal, null,
                )
                Closure.CAPSULE -> BottlePhotograph.Closure.Foil(length(usual), cap, metal, band)
                Closure.WAX -> BottlePhotograph.Closure.Wax(length(usual), cap)
                Closure.SCREW -> BottlePhotograph.Closure.Screw(length(min(usual, 58f)), cap)
                Closure.CROWN -> BottlePhotograph.Closure.Crown(cap)
                Closure.WOOD -> BottlePhotograph.Closure.Wood(cap)
                Closure.CORK -> BottlePhotograph.Closure.Cork(cap)
                Closure.CAGE -> BottlePhotograph.Closure.Cage(cap)
                Closure.SWING -> BottlePhotograph.Closure.Swing(cap)
                Closure.STOPPER -> BottlePhotograph.Closure.Stopper(cap)
            }
        }

    /** The paper round the neck, edged with gold. */
    private fun neckBand(colour: Int, density: Float): BottlePhotograph.Paper? {
        val g = geometry
        val rect = box(g.width / 2 - g.neck * 1.08f, g.shoulderStart - 17, g.neck * 2.16f, 15f)
        val wrap = BottlePhotograph.Wrap.facing(g.neck * 1.08f, rect.width(), 0.985f)
        val print = BottleShot.flat(wrap.length, rect.height(), density) { pen ->
            pen.fill(path(box(0f, 0f, wrap.length, rect.height())), Ink.of(colour))
            pen.fill(path(box(0f, 12f, wrap.length, 1.2f)), Ink.of(ScannedLabel.GOLD))
        }
        return print?.let { BottlePhotograph.Paper(it, rect, wrap, ScannedLabel.GOLD) }
    }

    /** What is cut or moulded in the glass, over the whole drawing. */
    private fun relief(text: LabelText, label: RectF, density: Float) = run {
        val fanned = silhouette == Silhouette.DECANTER && traits.ribbed != false
        val ribbed = silhouette != Silhouette.DECANTER &&
            (traits.ribbed == true || (silhouette == Silhouette.FACETED && traits.ribbed != false))
        if (!fanned && !ribbed && traits.embossed != true) return@run null
        val drawing = ScannedRelief(this)
        BottleShot.flat(geometry.width, 300f, density) { pen ->
            if (fanned) drawing.drawFan(pen)
            if (ribbed) drawing.drawRibs(if (silhouette == Silhouette.FACETED) 5 else 12, pen)
            if (traits.embossed == true) {
                if (silhouette == Silhouette.SWINGTOP) drawing.drawMouldedName(text, label, pen) else drawing.drawSeal(text, pen)
            }
        }
    }

    companion object {
        val CLEAR_GLASS = BottlePhotograph.Tint(0.0022f, 0.0010f, 0.0016f)

        /**
         * A colour read on a photo carries the room's dimness: a pale one is brought back to what
         * it lets through in full light, a dark one stays nearly as dark.
         */
        private fun exposed(colour: Int): FloatArray {
            val seen = BottlePixels.light(colour)
            val gain = max(1f, min(1.35f, 0.95f / max(0.001f, seen.max())))
            return FloatArray(3) { seen[it] * gain }
        }

        fun of(
            traits: LabelTraits, type: BeverageType, subtype: BeverageSubtype?, color: WineColor?, family: LabelFamily, fallback: BottleStyle,
        ): ScannedBottle {
            val resolved = if (traits.unreadableLabel != true) traits else traits.copy(
                paper = fallback.look.paper, ink = fallback.look.ink, accent = fallback.look.accent,
                frame = fallback.look.framed, band = fallback.look.banded,
            )
            val (shape, tint, seal) = usual(type, subtype, family, fallback)
            val silhouette = traits.bottleShape ?: shape
            val contour = if (traits.bottleShape == null) usualContour(type, subtype) ?: observedContour(shape, type)
            else observedContour(silhouette, type)
            val closure = traits.closure ?: when (silhouette) {
                Silhouette.DECANTER -> Closure.STOPPER
                Silhouette.SWINGTOP -> Closure.SWING
                Silhouette.CHAMPAGNE, Silhouette.PRESTIGE ->
                    if (type == BeverageType.BEER || type == BeverageType.CIDER) Closure.CAGE else Closure.FOIL
                Silhouette.LARGEBEER -> Closure.CAGE
                Silhouette.CLAVELIN -> Closure.WAX
                else -> seal
            }
            val cap = traits.closureColor ?: when (closure) {
                Closure.WOOD, Closure.CORK, Closure.CAGE -> 0x9E6939
                Closure.SWING -> 0xEFEFE9
                Closure.STOPPER -> 0xD6B782
                Closure.WAX -> if (silhouette == Silhouette.CLAVELIN) 0xF1E2C1 else 0x92202A
                Closure.CROWN, Closure.FOIL -> 0xD5A952
                Closure.SCREW -> 0x373432
                Closure.CAPSULE -> fallback.capsule.colour
            }
            return ScannedBottle(
                traits = resolved, silhouette = silhouette, closure = closure,
                glass = traits.glassColor ?: if (traits.liquidColor == null) tint else 0xFFFFFF,
                usualDrink = BottleStyle.tint(type, subtype, color, family), cap = cap,
                isVertical = type == BeverageType.SAKE && traits.shape == Shape.PORTRAIT && traits.neckLabel != true,
                geometry = Geometry.of(silhouette, traits, contour),
            )
        }

        /** The silhouette, the glass and the closure of a drink whose photo did not show them. */
        private fun usual(type: BeverageType, subtype: BeverageSubtype?, family: LabelFamily, fallback: BottleStyle): Triple<Silhouette, Int, Closure> = when (type) {
            BeverageType.BEER -> Triple(
                when (subtype) {
                    BeverageSubtype.TRIPLE -> Silhouette.LARGEBEER
                    BeverageSubtype.BRUNE, BeverageSubtype.BLANCHE -> Silhouette.STEINIE
                    else -> Silhouette.LONGNECK
                },
                if (subtype == BeverageSubtype.PILS) 0x254319 else 0x502008, Closure.CROWN,
            )
            BeverageType.SPIRIT -> Triple(
                when (subtype) {
                    BeverageSubtype.VODKA -> Silhouette.VODKA
                    BeverageSubtype.GIN -> Silhouette.APOTHECARY
                    BeverageSubtype.WHISKY -> Silhouette.MALT
                    BeverageSubtype.RUM -> Silhouette.RUM
                    BeverageSubtype.TEQUILA -> Silhouette.SQUARE
                    else -> Silhouette.ROUND
                },
                if (subtype == BeverageSubtype.GIN) 0x207377 else 0xFFFFFF,
                if (subtype in setOf(BeverageSubtype.VODKA, BeverageSubtype.GIN, BeverageSubtype.LIQUEUR)) Closure.SCREW else Closure.WOOD,
            )
            BeverageType.CIDER -> Triple(Silhouette.CHAMPAGNE, 0x34491F, Closure.CAGE)
            BeverageType.SAKE -> Triple(Silhouette.FLUTE, 0x1B5277, Closure.SCREW)
            BeverageType.OTHER -> Triple(Silhouette.BORDEAUX, 0xA9BFC5, Closure.SCREW)
            BeverageType.WINE -> {
                val shape = when {
                    subtype == BeverageSubtype.VIN_JAUNE -> Silhouette.CLAVELIN
                    subtype == BeverageSubtype.PORTO -> Silhouette.PORT
                    family == LabelFamily.RHONE -> Silhouette.RHONE
                    family == LabelFamily.ALSACE -> Silhouette.ALSACE
                    family == LabelFamily.GERMANY -> Silhouette.MOSEL
                    else -> when (fallback.shape) {
                        BottleShape.BORDEAUX -> Silhouette.BORDEAUX
                        BottleShape.BURGUNDY -> Silhouette.BURGUNDY
                        BottleShape.PROVENCE -> Silhouette.PROVENCE
                        BottleShape.FLUTE -> Silhouette.FLUTE
                        BottleShape.CHAMPAGNE -> Silhouette.CHAMPAGNE
                        BottleShape.WHISKY -> Silhouette.ROUND
                    }
                }
                val tint = when {
                    shape == Silhouette.CLAVELIN || shape == Silhouette.PORT -> 0x39200C
                    else -> when (fallback.glass) {
                        BottleGlass.GREEN -> 0x18251A
                        BottleGlass.OLIVE -> 0x55551B
                        BottleGlass.BROWN -> 0x41200C
                        BottleGlass.PINK, BottleGlass.GOLD, BottleGlass.AMBER -> 0xFFFFFF
                    }
                }
                val seal = when (shape) {
                    Silhouette.CLAVELIN -> Closure.WAX
                    Silhouette.CHAMPAGNE -> Closure.FOIL
                    else -> Closure.CAPSULE
                }
                Triple(shape, tint, seal)
            }
        }

        /** The real bottle a scan names, when its silhouette has a measured model. */
        private fun observedContour(silhouette: Silhouette, type: BeverageType): BottleContour? = when (silhouette) {
            Silhouette.BORDEAUX -> BottleContour.BORDEAUX
            Silhouette.BURGUNDY, Silhouette.RHONE -> BottleContour.BURGUNDY
            Silhouette.FLUTE -> if (type == BeverageType.SAKE) BottleContour.SAKE else BottleContour.FLUTE
            Silhouette.ALSACE, Silhouette.MOSEL -> BottleContour.FLUTE
            Silhouette.CHAMPAGNE -> BottleContour.CHAMPAGNE
            Silhouette.PROVENCE -> BottleContour.PROVENCE
            Silhouette.CLAVELIN -> BottleContour.CLAVELIN
            Silhouette.PORT -> BottleContour.PORT
            Silhouette.LONGNECK -> BottleContour.LONGNECK
            Silhouette.BELGIAN, Silhouette.STEINIE -> BottleContour.STEINIE
            Silhouette.LARGEBEER -> BottleContour.LARGE_BEER
            Silhouette.ROUND -> BottleContour.COGNAC
            Silhouette.SQUARE -> BottleContour.SQUARE
            Silhouette.APOTHECARY -> BottleContour.GIN
            Silhouette.VODKA -> BottleContour.VODKA
            Silhouette.RUM -> BottleContour.RUM
            Silhouette.TAPEREDROSE, Silhouette.PRESTIGE, Silhouette.ANTIQUE, Silhouette.STUBBY, Silhouette.DECANTER, Silhouette.BOURBON,
            Silhouette.MALT, Silhouette.TEQUILA, Silhouette.FACETED, Silhouette.SWINGTOP, Silhouette.TRAPPIST -> null
        }

        /** The usual bottle of a drink that is not wine, the one its shipped template shows. */
        private fun usualContour(type: BeverageType, subtype: BeverageSubtype?): BottleContour? = when (type) {
            BeverageType.WINE -> null
            BeverageType.BEER -> when (subtype) {
                BeverageSubtype.AMBER, BeverageSubtype.STOUT -> BottleContour.ALE
                BeverageSubtype.BRUNE, BeverageSubtype.BLANCHE -> BottleContour.STEINIE
                BeverageSubtype.TRIPLE -> BottleContour.LARGE_BEER
                else -> BottleContour.LONGNECK
            }
            BeverageType.SPIRIT -> when (subtype) {
                BeverageSubtype.WHISKY -> BottleContour.WHISKY
                BeverageSubtype.COGNAC -> BottleContour.COGNAC
                BeverageSubtype.ARMAGNAC -> BottleContour.BASQUAISE
                BeverageSubtype.RUM -> BottleContour.RUM
                BeverageSubtype.GIN -> BottleContour.GIN
                BeverageSubtype.TEQUILA -> BottleContour.SQUARE
                BeverageSubtype.VODKA -> BottleContour.VODKA
                BeverageSubtype.LIQUEUR -> BottleContour.LIQUEUR
                BeverageSubtype.EAU_DE_VIE -> BottleContour.FLUTE
                else -> BottleContour.DIGESTIF
            }
            BeverageType.CIDER -> BottleContour.CHAMPAGNE
            BeverageType.SAKE -> BottleContour.SAKE
            BeverageType.OTHER -> BottleContour.BORDEAUX
        }
    }
}
