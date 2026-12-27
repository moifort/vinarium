package com.polyforms.vinarium.shared.components.organisms

import android.util.LruCache
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.bottle.ArtworkFiles
import com.polyforms.vinarium.shared.bottle.BeverageArtwork
import com.polyforms.vinarium.shared.bottle.artworkColor
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.vineyard.VineyardAtlas
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Where a vineyard's photograph is drawn, and how. */
sealed interface VineyardLayout {
    /** The top of the home: it rises out of the sky behind the figures and fades into its own ground under the buttons. */
    data class Home(val type: BeverageType, val subtype: BeverageSubtype?) : VineyardLayout

    /** The top of a wine's page, filled whole. */
    data object Sheet : VineyardLayout
}

object VineyardPlaces {
    /** Where the picture starts below the top of the home, and how tall it is drawn. */
    const val HOME_TOP = 117f
    const val HOME_HEIGHT = 412f

    /** How far the home's sky runs on above its top: the room the page leaves the status bar. */
    const val HOME_LEAD = 64f

    /** The veil of light over the top of the home's sky, and how far down it fades out. */
    private const val HAZE_TOP = 0.33f
    const val HAZE_DEPTH = 190f

    /** The dusk's opacity at the top of the home in the dark, and how much it loses down its first stretch. */
    const val DUSK_TOP = 0.91f
    const val DUSK_FALL = 0.12f
    const val DUSK_FALL_DEPTH = 131f
    val dusk = Color(0xFF10172D)

    /** The haze and the dusk at the very top of the lead, carried on along their slope. */
    const val HAZE_LEAD = HAZE_TOP * (1 + HOME_LEAD / HAZE_DEPTH)
    const val DUSK_LEAD = DUSK_TOP + DUSK_FALL * HOME_LEAD / DUSK_FALL_DEPTH

    /** The colour the home's sky has at the top of its lead: what carries it on above, without a seam. */
    fun skyAbove(entry: BeverageArtwork.Landscape, isDark: Boolean): Color {
        val hazed = Color.White.copy(alpha = HAZE_LEAD).compositeOver(entry.skyColor)
        return if (isDark) dusk.copy(alpha = DUSK_LEAD).compositeOver(hazed) else hazed
    }
}

val BeverageArtwork.Landscape.skyColor: Color get() = Color(artworkColor(sky) or (0xFF shl 24))
val BeverageArtwork.Landscape.groundColor: Color get() = Color(artworkColor(ground) or (0xFF shl 24))

/** The decoded photographs, a few at a time: the one on screen and its neighbours in the home's carousel. */
object VineyardLibrary {
    private val pictures = LruCache<String, ImageBitmap>(6)
    fun cached(file: String): ImageBitmap? = pictures.get(file)
    fun decode(file: String): ImageBitmap? = cached(file) ?: ArtworkFiles.bitmap(file)?.asImageBitmap()?.also { pictures.put(file, it) }
}

/**
 * A wine's vineyard as a photograph, the same picture on the home and on the wine's sheet
 * (`VineyardPhoto.swift`). Its lower corners carry a light blur, as if seen through the nearest leaves.
 * Before the picture is decoded, its sky and its ground already stand in its place.
 */
@Composable
fun VineyardPhoto(/** Null while the wine's origin is not known yet: the sky alone. */ entry: BeverageArtwork.Landscape?, layout: VineyardLayout, modifier: Modifier = Modifier) {
    val isStill = LocalInspectionMode.current
    val file = entry?.file
    var picture by remember(file) { mutableStateOf(file?.let { if (isStill) VineyardLibrary.decode(it) else VineyardLibrary.cached(it) }) }
    val opacity = remember(file) { Animatable(if (picture == null) 0f else 1f) }
    LaunchedEffect(file) {
        if (file == null || picture != null) return@LaunchedEffect
        picture = withContext(Dispatchers.IO) { VineyardLibrary.decode(file) }
        opacity.animateTo(1f, tween(250))
    }
    val sky = entry?.skyColor ?: Color(0xFFA3C2E5)
    val ground = entry?.groundColor ?: Color(0xFF22220B)
    val isDark = Vinarium.colors.isDark
    Box(modifier.clipToBounds().clearAndSetSemantics {}) {
        when (layout) {
            is VineyardLayout.Home -> {
                Canvas(Modifier.fillMaxSize()) { homeSky(sky, ground) }
                picture?.let {
                    // Keep the mill, cliffs, abbey or hops visible beside the bottle on the right.
                    val mirror = layout.type == BeverageType.BEER &&
                        layout.subtype in setOf(null, BeverageSubtype.BLONDE, BeverageSubtype.STOUT, BeverageSubtype.TRIPLE, BeverageSubtype.OTHER)
                    Picture(
                        it,
                        Modifier.offset(y = (VineyardPlaces.HOME_LEAD + VineyardPlaces.HOME_TOP).dp).fillMaxWidth().height(VineyardPlaces.HOME_HEIGHT.dp)
                            .graphicsLayer {
                                alpha = opacity.value
                                scaleX = if (mirror) -1f else 1f
                                compositingStrategy = CompositingStrategy.Offscreen
                            }
                            .drawWithContent {
                                drawContent()
                                drawRect(Brush.verticalGradient(0f to Color.Transparent, 0.21f to Color.Black), blendMode = BlendMode.DstIn)
                            },
                    )
                }
                Canvas(Modifier.fillMaxSize()) { homeShade(ground, isDark, layout.type == BeverageType.WINE) }
            }
            VineyardLayout.Sheet -> {
                Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(sky, ground))))
                picture?.let { Picture(it, Modifier.fillMaxSize().graphicsLayer { alpha = opacity.value }) }
                val shade = Color(0xFF160F19)
                val stops = if (isDark) arrayOf(0f to VineyardPlaces.dusk.copy(alpha = 0.58f), 0.57f to shade.copy(alpha = 0f), 0.91f to shade.copy(alpha = 0.4f))
                else arrayOf(0.67f to shade.copy(alpha = 0f), 0.91f to shade.copy(alpha = 0.3f))
                Box(Modifier.fillMaxSize().background(Brush.verticalGradient(*stops)))
            }
        }
    }
}

/** The home's places are given in points from its top, below the lead. */
private fun DrawScope.homeSky(sky: Color, ground: Color) {
    val height = size.height / density
    val rest = height - VineyardPlaces.HOME_LEAD
    fun of(fraction: Float) = (VineyardPlaces.HOME_LEAD + fraction * rest) / height
    drawRect(Brush.verticalGradient(0f to sky, of(0.5f) to sky, of(0.85f) to ground))
    drawRect(
        Brush.verticalGradient(
            0f to Color.White.copy(alpha = VineyardPlaces.HAZE_LEAD),
            (VineyardPlaces.HOME_LEAD + VineyardPlaces.HAZE_DEPTH) / height to Color.White.copy(alpha = 0f),
        ),
    )
}

private fun DrawScope.homeShade(ground: Color, isDark: Boolean, isWine: Boolean) {
    val height = size.height / density
    val rest = height - VineyardPlaces.HOME_LEAD
    fun of(fraction: Float) = (VineyardPlaces.HOME_LEAD + fraction * rest) / height
    drawRect(Brush.verticalGradient(of(0.62f) to ground.copy(alpha = 0f), of(0.91f) to ground))
    if (isDark) {
        drawRect(
            Brush.verticalGradient(
                0f to VineyardPlaces.dusk.copy(alpha = VineyardPlaces.DUSK_LEAD),
                (VineyardPlaces.HOME_LEAD + VineyardPlaces.DUSK_FALL_DEPTH) / height to Color(0xFF1B203A).copy(alpha = VineyardPlaces.DUSK_TOP - VineyardPlaces.DUSK_FALL),
                of(0.46f) to Color(0xFF291D37).copy(alpha = 0.62f),
                of(0.65f) to Color(0xFF432429).copy(alpha = 0.13f),
                of(0.8f) to Color(0xFF432429).copy(alpha = 0f),
            ),
        )
    } else if (!isWine) {
        // A light haze behind the name keeps dark lettering legible on foliage.
        val haze = Color(0xFFEDF6FF)
        ellipticalGradient(
            listOf(0f to haze.copy(alpha = 0.93f), 0.43f to haze.copy(alpha = 0.67f), 0.9f to haze.copy(alpha = 0f)),
            Offset(size.width * 0.15f, (VineyardPlaces.HOME_LEAD + rest * 0.4f) * density), size.width * 0.75f, rest * 0.3f * density,
        )
    }
}

/** The photograph filling its box, then a blurred copy of it over its two lower corners. */
@Composable
private fun Picture(image: ImageBitmap, modifier: Modifier) {
    Box(modifier) {
        Image(image, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
        Image(
            image, null,
            Modifier.fillMaxSize()
                .graphicsLayer {
                    alpha = 0.83f
                    compositingStrategy = CompositingStrategy.Offscreen
                }
                .drawWithContent {
                    drawContent()
                    drawCorners()
                }
                .blur(1.5.dp),
            contentScale = ContentScale.Crop,
        )
    }
}

/** Keeps two soft ellipses at the lower corners, where the nearest leaves would be. */
private fun DrawScope.drawCorners() {
    val y = size.height * 0.97f
    val left = Brush.radialGradient(0.38f to Color.Black, 0.93f to Color.Transparent, center = Offset(0f, y), radius = size.width * 0.33f)
    val right = Brush.radialGradient(0.38f to Color.Black, 0.93f to Color.Transparent, center = Offset(size.width, y), radius = size.width * 0.35f)
    drawIntoCanvas { canvas ->
        canvas.saveLayer(Rect(Offset.Zero, size), Paint().apply { blendMode = BlendMode.DstIn })
        drawRect(left)
        drawRect(right)
        canvas.restore()
    }
}

@Preview
@Composable
private fun VineyardPhotoPreview() = PreviewSurface {
    VineyardPhoto(VineyardAtlas.photo(BeverageType.WINE, null, "France", "Margaux", "Bordeaux"), VineyardLayout.Sheet, Modifier.size(402.dp, 420.dp))
}
