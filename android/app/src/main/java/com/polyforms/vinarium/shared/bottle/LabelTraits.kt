package com.polyforms.vinarium.shared.bottle

import com.polyforms.vinarium.graphql.fragment.LabelTraitsFields
import com.polyforms.vinarium.graphql.type.BottleClosure
import com.polyforms.vinarium.graphql.type.BottleShape
import com.polyforms.vinarium.graphql.type.LabelBandPlace
import com.polyforms.vinarium.graphql.type.LabelCut
import com.polyforms.vinarium.graphql.type.LabelEmblem
import com.polyforms.vinarium.graphql.type.LabelShape
import com.polyforms.vinarium.graphql.type.LabelTraitsInput
import com.polyforms.vinarium.graphql.type.LabelTypeface
import com.polyforms.vinarium.shared.asOptional
import kotlinx.serialization.Serializable

/**
 * What a label looks like, as the scan read it off the photo, and the optional bottle details
 * visible in the same photo. Older scans only have the paper and type: each missing detail uses the
 * beverage's or the region's default, independently of the label's design.
 */
@Serializable
data class LabelTraits(
    val paper: Int,
    val ink: Int,
    val accent: Int? = null,
    val metallic: Boolean = false,
    val typeface: Typeface,
    val capitals: Boolean = false,
    val frame: Boolean = false,
    val band: Boolean = false,
    val emblem: Emblem = Emblem.NONE,
    val shape: Shape = Shape.PORTRAIT,
    val bottleShape: Silhouette? = null,
    val glassColor: Int? = null,
    val liquidColor: Int? = null,
    val closure: Closure? = null,
    val closureColor: Int? = null,
    val ribbed: Boolean? = null,
    val thickBase: Boolean? = null,
    val neckBandColor: Int? = null,
    val bodyWidth: Int? = null,
    val neckWidth: Int? = null,
    val shoulderStart: Int? = null,
    val shoulderEnd: Int? = null,
    val capsuleHeight: Int? = null,
    val labelTop: Int? = null,
    val labelHeight: Int? = null,
    val labelWidth: Int? = null,
    val embossed: Boolean? = null,
    val directPrint: Boolean? = null,
    val neckLabel: Boolean? = null,
    val unreadableLabel: Boolean? = null,
    val cut: Cut? = null,
    val bandColor: Int? = null,
    val bandPlace: BandPlace? = null,
    /** Degrees the name climbs to the right, negative when it goes down. */
    val titleSlant: Int? = null,
    /** The name alone is in gold or silver. */
    val titleMetallic: Boolean? = null,
) {
    // Every value is spelled as the API spells it.
    enum class Typeface { DIDONE, GARALDE, SCRIPT, SLAB, BLACKLETTER, HAND, GEOMETRIC_SANS, HUMANIST_SANS }
    enum class Emblem { CASTLE, CREST, KEYS, GRAPES, MOUNTAINS, SUN, STARS, ILLUSTRATION, NONE }
    enum class Shape { PORTRAIT, LANDSCAPE, SQUARE, OVAL, SHIELD, IRREGULAR }
    enum class Silhouette(
        /** The sheet of glass of a silhouette without a measured outline. */
        val sheet: String,
    ) {
        BORDEAUX("bordeaux"), BURGUNDY("burgundy"), FLUTE("flute"), PROVENCE("provence"), CHAMPAGNE("champagne"), ROUND("round"),
        SQUARE("square"), STUBBY("stubby"), LONGNECK("longneck"), CLAVELIN("clavelin"), ALSACE("alsace"), MOSEL("mosel"),
        TAPEREDROSE("taperedRose"), RHONE("rhone"), PRESTIGE("prestige"), PORT("port"), ANTIQUE("antique"), DECANTER("decanter"),
        BOURBON("bourbon"), APOTHECARY("apothecary"), MALT("malt"), VODKA("vodka"), RUM("rum"), TEQUILA("tequila"), FACETED("faceted"),
        BELGIAN("belgian"), STEINIE("steinie"), SWINGTOP("swingTop"), TRAPPIST("trappist"), LARGEBEER("largeBeer"),
    }

    enum class Closure { CAPSULE, WAX, FOIL, SCREW, WOOD, CROWN, CAGE, CORK, SWING, STOPPER }

    /** How the top of the paper is cut. */
    enum class Cut { STRAIGHT, ARCHED, CRENELLATED, NOTCHED, SCALLOPED, TORN }
    enum class BandPlace { TOP, MIDDLE, BOTTOM }

    /** The traits as `addBeverage` takes them back, unchanged. */
    val graphQLInput: LabelTraitsInput
        get() = LabelTraitsInput(
            accent = accent?.let(::hexString).asOptional(),
            band = band,
            bandColor = bandColor?.let(::hexString).asOptional(),
            bandPlace = bandPlace?.let { LabelBandPlace.safeValueOf(it.name) }.asOptional(),
            bodyWidth = bodyWidth.asOptional(),
            bottleShape = bottleShape?.let { BottleShape.safeValueOf(it.name) }.asOptional(),
            capitals = capitals,
            capsuleHeight = capsuleHeight.asOptional(),
            closure = closure?.let { BottleClosure.safeValueOf(it.name) }.asOptional(),
            closureColor = closureColor?.let(::hexString).asOptional(),
            cut = cut?.let { LabelCut.safeValueOf(it.name) }.asOptional(),
            directPrint = directPrint.asOptional(),
            emblem = LabelEmblem.safeValueOf(emblem.name),
            embossed = embossed.asOptional(),
            frame = frame,
            glassColor = glassColor?.let(::hexString).asOptional(),
            ink = hexString(ink),
            labelHeight = labelHeight.asOptional(),
            labelTop = labelTop.asOptional(),
            labelWidth = labelWidth.asOptional(),
            liquidColor = liquidColor?.let(::hexString).asOptional(),
            metallic = metallic,
            neckBandColor = neckBandColor?.let(::hexString).asOptional(),
            neckLabel = neckLabel.asOptional(),
            neckWidth = neckWidth.asOptional(),
            paper = hexString(paper),
            ribbed = ribbed.asOptional(),
            shape = LabelShape.safeValueOf(shape.name),
            shoulderEnd = shoulderEnd.asOptional(),
            shoulderStart = shoulderStart.asOptional(),
            thickBase = thickBase.asOptional(),
            titleMetallic = titleMetallic.asOptional(),
            titleSlant = titleSlant.asOptional(),
            typeface = LabelTypeface.safeValueOf(typeface.name),
            unreadableLabel = unreadableLabel.asOptional(),
        )

    companion object {
        /** Null when the paper, the ink or the type is one this build cannot read. */
        fun of(f: LabelTraitsFields?): LabelTraits? {
            if (f == null) return null
            return LabelTraits(
                paper = hex(f.paper) ?: return null,
                ink = hex(f.ink) ?: return null,
                accent = hex(f.accent),
                metallic = f.metallic,
                typeface = named<Typeface>(f.typeface.rawValue) ?: return null,
                capitals = f.capitals,
                frame = f.frame,
                band = f.band,
                emblem = named<Emblem>(f.emblem.rawValue) ?: Emblem.NONE,
                shape = named<Shape>(f.shape.rawValue) ?: Shape.PORTRAIT,
                bottleShape = named<Silhouette>(f.bottleShape?.rawValue),
                glassColor = hex(f.glassColor),
                liquidColor = hex(f.liquidColor),
                closure = named<Closure>(f.closure?.rawValue),
                closureColor = hex(f.closureColor),
                ribbed = f.ribbed,
                thickBase = f.thickBase,
                neckBandColor = hex(f.neckBandColor),
                bodyWidth = f.bodyWidth,
                neckWidth = f.neckWidth,
                shoulderStart = f.shoulderStart,
                shoulderEnd = f.shoulderEnd,
                capsuleHeight = f.capsuleHeight,
                labelTop = f.labelTop,
                labelHeight = f.labelHeight,
                labelWidth = f.labelWidth,
                embossed = f.embossed,
                directPrint = f.directPrint,
                neckLabel = f.neckLabel,
                unreadableLabel = f.unreadableLabel,
                cut = named<Cut>(f.cut?.rawValue),
                bandColor = hex(f.bandColor),
                bandPlace = named<BandPlace>(f.bandPlace?.rawValue),
                titleSlant = f.titleSlant,
                titleMetallic = f.titleMetallic,
            )
        }

        private inline fun <reified T : Enum<T>> named(value: String?): T? = enumValues<T>().firstOrNull { it.name == value }

        fun hex(text: String?): Int? =
            text?.takeIf { it.length == 7 && it.startsWith("#") }?.drop(1)?.toIntOrNull(16)

        fun hexString(value: Int): String = "#%06x".format(java.util.Locale.ROOT, value)
    }
}
