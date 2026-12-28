package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.asComposePath
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.bottle.BottleContour
import com.polyforms.vinarium.shared.components.organisms.ellipticalGradient
import com.polyforms.vinarium.shared.components.styles.Vinarium

enum class FreeSlotFraming {
    /** A card of the cave's rails, its bottle fading out above the caption. */
    CARD,

    /** A slot of a move, its bottle running down to the edge. */
    THUMBNAIL,

    /** The glass alone, stretched behind a line of text. */
    BAND
}

/** What is written on a free slot. */
val freeSlotInk: Color
    @Composable @ReadOnlyComposable get() = if (Vinarium.colors.isDark) Color(0xFFECF5FF) else Color(0xFF254E66)

/** The disc behind a free slot's plus. */
val freeSlotPlus: Color
    @Composable @ReadOnlyComposable get() = if (Vinarium.colors.isDark) Color(0x2BE1FAFF) else Color.White.copy(alpha = 0.66f)

/**
 * The ground of a free slot: cool glass, with the faint outline of a bottle leaning as the bottles
 * beside it do (`FreeSlotArt.swift`).
 */
@Composable
fun FreeSlotArt(framing: FreeSlotFraming, modifier: Modifier = Modifier) {
    val isDark = Vinarium.colors.isDark
    Box(modifier.fillMaxSize().clipToBounds()) {
        Canvas(Modifier.fillMaxSize()) {
            val glass = if (isDark) listOf(Color(0xFF334A63), Color(0xFF223142), Color(0xFF121921)) else listOf(Color(0xFFC1D9E7), Color(0xFFDCEAF2), Color(0xFFC8DCE9))
            drawRect(Brush.linearGradient(glass, Offset.Zero, Offset(size.width, size.height)))
            val light = if (isDark) Color(0x4573909D) else Color(0xFFEFF6FF)
            ellipticalGradient(listOf(0f to light, 1f to light.copy(alpha = 0f)), Offset(size.width * 0.76f, 0f), size.width * 0.66f, size.height * 0.66f)
        }
        if (framing == FreeSlotFraming.BAND) return@Box
        val isCard = framing == FreeSlotFraming.CARD
        val ink = if (isDark) Color(0xFFCAEBFF) else Color(0xFF527F98)
        Canvas(
            Modifier.fillMaxSize().then(
                if (!isCard) Modifier else Modifier.graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
                    drawContent()
                    drawRect(Brush.verticalGradient(0.36f to Color.Black, 0.71f to Color.Transparent), blendMode = BlendMode.DstIn)
                },
            ),
        ) {
            // A point of the card's own drawing, 166 points wide.
            val unit = if (isCard) size.width / 166 else minOf(size.width / 56, size.height / 72) * 0.54f
            val (x, y) = if (isCard) 14f to -8f else size.width * 0.46f / unit - 26 to size.height * 0.55f / unit - 56
            withTransform({
                scale(unit, unit, Offset.Zero)
                translate(x, y)
                rotate(if (isCard) 14f else -20f, Offset(26f, 56f))
            }) {
                drawPath(
                    bottle,
                    Brush.horizontalGradient(0f to ink.copy(alpha = 0.045f), 0.19f to ink.copy(alpha = 0.15f), 0.51f to ink.copy(alpha = 0.035f), 1f to ink.copy(alpha = 0.01f), startX = 0f, endX = 52f),
                )
                drawPath(bottle, ink.copy(alpha = 0.35f), style = Stroke(if (isCard) 1.25f else 2.1f))
            }
        }
    }
}

/** A Bordeaux's neck and shoulders, 52 units wide; the foot runs on below the card. */
private val bottle: Path by lazy {
    val contour = BottleContour.BORDEAUX
    val unit = 26 / contour.radius
    val top = 39 - (contour.shoulderStart + 28) * unit
    contour.path(26f, top, top + contour.height * unit).asComposePath()
}

@Preview
@Composable
private fun FreeSlotArtPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), Arrangement.spacedBy(10.dp)) {
        FreeSlotArt(FreeSlotFraming.CARD, Modifier.size(166.dp, 110.dp))
        FreeSlotArt(FreeSlotFraming.THUMBNAIL, Modifier.size(56.dp, 72.dp))
        FreeSlotArt(FreeSlotFraming.BAND, Modifier.size(300.dp, 64.dp))
    }
}
