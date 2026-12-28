package com.polyforms.vinarium

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelText
import com.polyforms.vinarium.shared.bottle.LabelTraits
import com.polyforms.vinarium.shared.bottle.LabelTraits.BandPlace
import com.polyforms.vinarium.shared.bottle.LabelTraits.Closure
import com.polyforms.vinarium.shared.bottle.LabelTraits.Cut
import com.polyforms.vinarium.shared.bottle.LabelTraits.Emblem
import com.polyforms.vinarium.shared.bottle.LabelTraits.Shape
import com.polyforms.vinarium.shared.bottle.LabelTraits.Silhouette
import com.polyforms.vinarium.shared.bottle.LabelTraits.Typeface
import com.polyforms.vinarium.shared.components.organisms.BottleArtwork
import com.polyforms.vinarium.shared.components.styles.Vinarium
import kotlinx.coroutines.flow.map

/** The scanned bottles of the iOS gallery (`DebugScannedBottles.swift`), to compare both engines. */
private class Sample(
    val name: String, val type: BeverageType = BeverageType.WINE, val subtype: BeverageSubtype? = null, val color: WineColor? = null,
    val family: LabelFamily? = null, val vineyard: String? = null, val classification: String? = null, val year: Int? = null, val traits: LabelTraits? = null,
)

private val drawn = listOf(
    Sample(
        "Château La Tour Blanche", subtype = BeverageSubtype.SWEET, color = WineColor.WHITE, family = LabelFamily.SWEET, vineyard = "Sauternes",
        classification = "1er Cru Classé en 1855", year = 2022,
        traits = LabelTraits(
            0xFBFBF8, 0x1A1A1A, 0xD4AF37, typeface = Typeface.GARALDE, capitals = true, band = true, emblem = Emblem.CASTLE, bottleShape = Silhouette.BORDEAUX,
            glassColor = 0xFFFFFF, liquidColor = 0xEAB32A, closure = Closure.CAPSULE, closureColor = 0xEFE6CF, labelTop = 33, labelHeight = 43, labelWidth = 96,
            cut = Cut.CRENELLATED, bandColor = 0x1C2340, bandPlace = BandPlace.BOTTOM, titleSlant = 14, titleMetallic = true,
        ),
    ),
    Sample(
        "Château-Chalon", subtype = BeverageSubtype.VIN_JAUNE, color = WineColor.WHITE, vineyard = "Jura",
        traits = LabelTraits(
            0xF5E9CC, 0x845221, typeface = Typeface.GARALDE, capitals = true, emblem = Emblem.CASTLE, shape = Shape.IRREGULAR, glassColor = 0x43260C,
            closureColor = 0xF4E8C9, capsuleHeight = 23, labelTop = 57, labelHeight = 35, labelWidth = 93, embossed = true,
        ),
    ),
    Sample(
        "Miraval", color = WineColor.ROSE, family = LabelFamily.PROVENCE, vineyard = "Provence",
        traits = LabelTraits(
            0x261B19, 0xFFF9E5, 0xDDAD6C, typeface = Typeface.GARALDE, capitals = true, frame = true, emblem = Emblem.ILLUSTRATION, shape = Shape.OVAL,
            bottleShape = Silhouette.TAPEREDROSE, glassColor = 0xFFFFFF, liquidColor = 0xFFD8BC, closure = Closure.CAPSULE, closureColor = 0xC19B54,
            bodyWidth = 39, neckWidth = 10, shoulderStart = 34, shoulderEnd = 62, capsuleHeight = 25, labelTop = 65, labelHeight = 17, labelWidth = 43,
        ),
    ),
    Sample(
        "Rémy Martin XO", BeverageType.SPIRIT, BeverageSubtype.COGNAC,
        traits = LabelTraits(
            0xE2C799, 0x39211B, 0xAA121A, typeface = Typeface.GARALDE, capitals = true, frame = true, emblem = Emblem.CREST, shape = Shape.OVAL,
            bottleShape = Silhouette.DECANTER, liquidColor = 0xAB3D04, closure = Closure.STOPPER, labelTop = 51, labelHeight = 29, labelWidth = 38,
        ),
    ),
    Sample(
        "Woodford Reserve", BeverageType.SPIRIT, BeverageSubtype.WHISKY,
        traits = LabelTraits(
            0xF5DDBC, 0xFFF9DD, 0x67321B, typeface = Typeface.GARALDE, capitals = true, band = true, shape = Shape.LANDSCAPE, bottleShape = Silhouette.BOURBON,
            liquidColor = 0xB44304, closure = Closure.WOOD, closureColor = 0x593322, neckBandColor = 0x593322, labelTop = 50, labelHeight = 36, labelWidth = 95,
            directPrint = true,
        ),
    ),
    Sample(
        "Grolsch", BeverageType.BEER, BeverageSubtype.PILS,
        traits = LabelTraits(
            0xFEFEFA, 0x005736, 0xBC1621, typeface = Typeface.SCRIPT, emblem = Emblem.CREST, shape = Shape.OVAL, bottleShape = Silhouette.SWINGTOP,
            glassColor = 0x557A09, closure = Closure.SWING, labelTop = 24, labelHeight = 16, labelWidth = 100, embossed = true, neckLabel = true,
        ),
    ),
    Sample(
        "Duvel", BeverageType.BEER, BeverageSubtype.BLONDE,
        traits = LabelTraits(
            0xFAFAFA, 0xBA041B, 0xB98D54, typeface = Typeface.BLACKLETTER, emblem = Emblem.CREST, shape = Shape.SQUARE, bottleShape = Silhouette.BELGIAN,
            glassColor = 0x722A04, closureColor = 0xD4B779, labelTop = 53, labelHeight = 37, labelWidth = 99,
        ),
    ),
)

private val templates = listOf(BeverageType.CIDER to null, BeverageType.SAKE to null, BeverageType.OTHER to null, BeverageType.SPIRIT to BeverageSubtype.RUM, BeverageType.SPIRIT to BeverageSubtype.GIN, BeverageType.BEER to BeverageSubtype.IPA)
    .map { (type, subtype) -> Sample((subtype?.id ?: type.id).replaceFirstChar(Char::uppercase), type, subtype) }

private val families = listOf(
    Sample("Pavillon Rouge", color = WineColor.RED, family = LabelFamily.CHATEAU, vineyard = "Margaux", year = 2015),
    Sample("Les Charmes", color = WineColor.WHITE, family = LabelFamily.BURGUNDY, vineyard = "Meursault", classification = "1er Cru", year = 2020),
    Sample("Special Cuvée", subtype = BeverageSubtype.SPARKLING, color = WineColor.WHITE, family = LabelFamily.CHAMPAGNE, vineyard = "Champagne"),
    Sample("Whispering", color = WineColor.ROSE, family = LabelFamily.PROVENCE, vineyard = "Côtes de Provence", year = 2024),
    Sample("Riesling", color = WineColor.WHITE, family = LabelFamily.ALSACE, vineyard = "Alsace", year = 2021),
    Sample("Tignanello", color = WineColor.RED, family = LabelFamily.ITALY, vineyard = "Toscana", year = 2019),
    Sample("Côte Rôtie", color = WineColor.RED, family = LabelFamily.RHONE, vineyard = "Côte-Rôtie", year = 2017),
    Sample("Monte Bello", color = WineColor.RED, family = LabelFamily.NEW_WORLD, vineyard = "Santa Cruz Mountains", year = 2016),
)

@Composable
fun DebugBottles(name: String) {
    val samples = when (name) { "drawnBottles" -> drawn; "templateBottles" -> templates; else -> families }
    FlowRow(Modifier.fillMaxSize().background(Vinarium.colors.groupedBackground).statusBarsPadding(), maxItemsInEachRow = 2) {
        for (sample in samples) {
            val style = BottleStyle.of(sample.name, sample.type, sample.subtype, sample.color, sample.family, sample.traits, sample.year)
            Column(Modifier.weight(1f).padding(bottom = 8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                BottleArtwork(style, LabelText(null, sample.name, sample.year, sample.vineyard, sample.classification, style.kind), 198.dp)
                Text(sample.name, style = Vinarium.type.caption, color = Vinarium.colors.label)
            }
        }
    }
}
