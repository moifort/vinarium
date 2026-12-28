package com.polyforms.vinarium.features.cellar.components.organisms

import android.graphics.Bitmap
import android.graphics.BlurMaskFilter
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
import android.graphics.Shader
import android.util.LruCache
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.core.graphics.applyCanvas
import androidx.core.graphics.createBitmap
import androidx.core.graphics.withRotation
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveCard
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.dashboard.components.molecules.HomeWineBackdrop
import com.polyforms.vinarium.features.wines.tint
import com.polyforms.vinarium.shared.SnapshotCaches
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.bottle.BottleDarkroom
import com.polyforms.vinarium.shared.bottle.BottleOrder
import com.polyforms.vinarium.shared.bottle.BottlePrints
import kotlin.math.roundToInt
import kotlinx.coroutines.isActive

/** How the bottle stands in its card. */
enum class CaveFraming {
    /** Leaning to the right on the left of the card, fading out above the caption. */
    CARD,

    /** Leaning to the left, whole down to the edge: the slot's tag has the top right corner. */
    THUMBNAIL;

    /** The bottle's drawn height, cropped by the card to its label. */
    fun bottleHeight(size: DpSize): Dp = if (this == CARD) 204.dp else minOf(size.height * 2.2f, size.width * 3.1f)
    internal fun labelX(width: Float, density: Float) = if (this == CARD) minOf(width * 0.23f, 42 * density) else width * 0.45f
    internal fun labelY(height: Float) = height * if (this == CARD) 0.40f else 0.72f
    internal val lean: Float get() = if (this == CARD) 12f else -20f
}

/**
 * The top of a cave card: the bottle framed close on its label, tilted, over the wine's ground. The
 * bottle with its shadow is flattened into one picture away from the main thread and kept: drawn live,
 * each card would cost a blur and a mask on every frame of a scroll (`CaveCardArt.swift`).
 */
@Composable
fun CaveCardArt(card: CaveCard, size: DpSize, modifier: Modifier = Modifier, framing: CaveFraming = CaveFraming.CARD) {
    val density = LocalDensity.current.density
    val order = remember(card.style, card.label, size, framing, density) {
        CavePicture(BottleOrder.of(card.style, card.label, legible = true, framing.bottleHeight(size).value, density), size, framing, density)
    }
    val isStill = LocalInspectionMode.current
    // A card that changes keeps its last picture until the new one is ready.
    var last by remember { mutableStateOf<Bitmap?>(null) }
    val picture = if (isStill) remember(order) { CavePictures.now(order) } else CavePictures.picture(order) ?: last
    val opacity = remember { Animatable(if (picture == null) 0f else 1f) }
    LaunchedEffect(order) {
        if (isStill) return@LaunchedEffect
        // Never past a failure: it would show another wine.
        last = CavePictures.make(order)
        opacity.animateTo(1f, tween(200, easing = LinearOutSlowInEasing))
    }
    val image = remember(picture) { picture?.asImageBitmap() }
    Box(modifier.size(size).clearAndSetSemantics {}) {
        HomeWineBackdrop(card.tint, square = true)
        if (image != null) Image(image, null, Modifier.fillMaxSize().graphicsLayer { alpha = opacity.value }, contentScale = ContentScale.FillBounds)
    }
}

internal data class CavePicture(val order: BottleOrder, val size: DpSize, val framing: CaveFraming, val density: Float)

/** The flattened bottles of the cave's cards. */
internal object CavePictures {
    private val pictures = object : LruCache<CavePicture, Bitmap>(64 * 1024 * 1024) {
        override fun sizeOf(key: CavePicture, value: Bitmap) = value.byteCount
    }

    init {
        // The labels belong to the account that leaves.
        SnapshotCaches.alsoClear(pictures::evictAll)
    }

    fun picture(order: CavePicture): Bitmap? = pictures.get(order)

    /** The bottle's own picture is not kept: the card is, on disk too. A wine has a card per bottle: the first one made serves the others. */
    suspend fun make(order: CavePicture): Bitmap? {
        picture(order)?.let { return it }
        val account = accountScope
        BottlePrints.find(order)?.let { print -> return print.also { if (account.isActive) pictures.put(order, it) } }
        return BottleDarkroom.developInto(order.order, done = { picture(order) }) { bottle ->
            flatten(order, bottle).also {
                if (account.isActive) pictures.put(order, it)
                BottlePrints.keep(order, it, account)
            }
        }
    }

    /** Without waiting, for a preview that draws a single frame. */
    fun now(order: CavePicture): Bitmap? = picture(order) ?: BottleDarkroom.developNow(order.order)?.let { flatten(order, it) }?.also { pictures.put(order, it) }

    private fun flatten(order: CavePicture, bottle: Bitmap): Bitmap {
        val density = order.density
        val (width, height) = order.size.width.value * density to order.size.height.value * density
        val framing = order.framing
        val style = order.order.style
        val scale = framing.bottleHeight(order.size).value * density / 300
        val (x, y) = framing.labelX(width, density) to framing.labelY(height)
        val left = x - style.labelCenter.x * scale
        val top = y - style.labelCenter.y * scale
        val place = RectF(left, top, left + style.canvasWidth * scale, top + 300 * scale)
        val picture = createBitmap(maxOf(1, width.roundToInt()), maxOf(1, height.roundToInt()))
        picture.applyCanvas {
            withRotation(framing.lean, x, y) {
                // The glass sits on its ground like an object, not a sticker.
                val drop = 4 * density * maxOf(scale / density, 0.5f)
                val pixel = bottle.height / place.height()
                val offset = IntArray(2)
                val shade = bottle.extractAlpha(Paint().apply { maskFilter = BlurMaskFilter(maxOf(1f, drop * pixel), BlurMaskFilter.Blur.NORMAL) }, offset)
                val shadow = RectF(0f, 0f, shade.width / pixel, shade.height / pixel).apply { offset(left + offset[0] / pixel, top + drop + offset[1] / pixel) }
                val smooth = Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG)
                drawBitmap(shade, null, shadow, Paint(smooth).apply { alpha = 89 })
                drawBitmap(bottle, null, place, smooth)
                shade.recycle()
            }
            if (framing == CaveFraming.CARD) drawRect(0f, 0f, width, height, Paint().apply {
                xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
                shader = LinearGradient(0f, height * 0.44f, 0f, height * 0.74f, android.graphics.Color.BLACK, android.graphics.Color.TRANSPARENT, Shader.TileMode.CLAMP)
            })
        }
        return picture
    }
}

@Preview
@Composable
private fun CaveCardArtPreview() = PreviewSurface {
    Row(Modifier.padding(16.dp), Arrangement.spacedBy(10.dp)) {
        val card = CaveCard.of(CellarFixtures.wines[0])
        CaveCardArt(card, DpSize(166.dp, 110.dp))
        CaveCardArt(card, DpSize(56.dp, 72.dp), framing = CaveFraming.THUMBNAIL)
    }
}
