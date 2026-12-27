package com.polyforms.vinarium.features.wines.components.molecules

import android.graphics.RectF
import android.util.LruCache
import android.graphics.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.BlurredEdgeTreatment
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.ImageBitmap
import android.graphics.Paint
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.core.graphics.createBitmap
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.WinesShowcase
import com.polyforms.vinarium.graphql.type.Region
import com.polyforms.vinarium.shared.bottle.ArtworkFiles
import com.polyforms.vinarium.shared.bottle.BeverageArtwork
import com.polyforms.vinarium.shared.components.organisms.groundColor
import com.polyforms.vinarium.shared.components.organisms.skyColor
import kotlin.math.max
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Which part of the picture the card shows, once the picture covers it. */
data class LandscapeFraming(
    val zoom: Float = 1f,
    val flipped: Boolean = false,
    /** Where the picture sits on what overflows: 0 its leading or top edge, 1 the other. */
    val anchorX: Float = 0.5f,
    val anchorY: Float = 0.5f,
    /** A shift on top of that, in card sizes. */
    val shiftX: Float = 0f,
    val shiftY: Float = 0f,
)

/**
 * A photograph filling a small card, drawn once at the card's size: a shelf of them would otherwise
 * keep full-screen pictures in memory. Its sky and ground stand in until it is read
 * (`LandscapeFill.swift`).
 */
@Composable
fun LandscapeFill(
    landscape: BeverageArtwork.Landscape?,
    modifier: Modifier = Modifier,
    framing: LandscapeFraming = LandscapeFraming(),
    /** Melts the lower part into its own blur, for white words. */
    blursCaption: Boolean = false,
) {
    val isStill = LocalInspectionMode.current
    val sky = landscape?.skyColor ?: Color(0xFFA3C2E5)
    val ground = landscape?.groundColor ?: Color(0xFF22220B)
    BoxWithConstraints(modifier.fillMaxSize().background(Brush.verticalGradient(listOf(sky, ground))).clearAndSetSemantics {}) {
        val order = CardOrder(landscape?.file, constraints.maxWidth, constraints.maxHeight, framing)
        var drawn by remember(landscape?.file) { mutableStateOf(LandscapeCards.cached(order) ?: if (isStill) LandscapeCards.draw(order) else null) }
        LaunchedEffect(order) { drawn = withContext(Dispatchers.Default) { LandscapeCards.draw(order) } ?: drawn }
        val picture = drawn ?: return@BoxWithConstraints
        Image(picture, null, Modifier.fillMaxSize(), contentScale = ContentScale.FillBounds)
        if (blursCaption) {
            Image(
                picture, null,
                Modifier.fillMaxSize()
                    .graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }
                    .drawWithContent {
                        drawContent()
                        drawRect(Brush.verticalGradient(0.26f to Color.Transparent, 0.52f to Color.Black), blendMode = BlendMode.DstIn)
                    }
                    .blur(28.dp, BlurredEdgeTreatment.Rectangle),
                contentScale = ContentScale.FillBounds,
                colorFilter = ColorFilter.tint(Color(red = 0.72f, green = 0.72f, blue = 0.72f), BlendMode.Modulate),
            )
        }
    }
}

private data class CardOrder(val file: String?, val width: Int, val height: Int, val framing: LandscapeFraming)

private object LandscapeCards {
    private val cards = object : LruCache<CardOrder, ImageBitmap>(16 * 1024) {
        override fun sizeOf(key: CardOrder, value: ImageBitmap) = value.width * value.height * 4 / 1024
    }

    fun cached(order: CardOrder): ImageBitmap? = cards.get(order)

    fun draw(order: CardOrder): ImageBitmap? {
        cached(order)?.let { return it }
        val (file, width, height, framing) = order
        if (file == null || width <= 0 || height <= 0) return null
        val picture = ArtworkFiles.bitmap(file) ?: return null
        val cover = max(width.toFloat() / picture.width, height.toFloat() / picture.height) * framing.zoom
        val (wide, tall) = picture.width * cover to picture.height * cover
        val x = (width - wide) * framing.anchorX + width * framing.shiftX
        val y = (height - tall) * framing.anchorY + height * framing.shiftY
        val card = createBitmap(width, height)
        Canvas(card).apply {
            if (framing.flipped) scale(-1f, 1f, x + wide / 2, 0f)
            // One pixel over each edge: a width that falls between two would leave the last column half black.
            drawBitmap(picture, null, RectF(x - 1, y - 1, x + wide + 1, y + tall + 1), Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG))
        }
        return card.asImageBitmap().also { cards.put(order, it) }
    }
}

@Preview
@Composable
private fun LandscapeFillPreview() = PreviewSurface {
    LandscapeFill(WinesShowcase.Card.Region("Bourgogne").landscape, Modifier.size(300.dp, 172.dp), LandscapeFraming(1.15f, anchorX = 0f, anchorY = 0.83f), blursCaption = true)
}
