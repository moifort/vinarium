package com.polyforms.vinarium.shared.components.organisms

import android.graphics.Bitmap
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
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
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.BlurredEdgeTreatment
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.BottleDarkroom
import com.polyforms.vinarium.shared.bottle.BottleOrder
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelText
import kotlin.math.max

/**
 * A whole bottle with its label written on it: a photograph worked out from the glass of its shape
 * and from the label of the wine's family (`BottleArtwork.swift`). Laid out in a 300-unit-tall space
 * scaled to `height`. [BottleDarkroom] develops it off the main thread and keeps it: a bottle already
 * seen shows at once, a new one fades in.
 */
@Composable
fun BottleArtwork(
    style: BottleStyle,
    text: LabelText,
    height: Dp,
    modifier: Modifier = Modifier,
    /** The label set large enough to read where the bottle is cropped to its label. */
    legible: Boolean = false,
    shadow: Boolean = true,
) {
    val density = LocalDensity.current
    val order = remember(style, text, legible, height, density.density) { BottleOrder.of(style, text, legible, height.value, density.density) }
    val isStill = LocalInspectionMode.current
    // A wine that changes keeps its last picture until the new one is ready.
    var last by remember { mutableStateOf<Bitmap?>(null) }
    // A preview draws a single frame: it cannot wait for the darkroom.
    val picture = if (isStill) remember(order) { BottleDarkroom.developNow(order) } else BottleDarkroom.picture(order) ?: last
    val opacity = remember { Animatable(if (picture == null) 0f else 1f) }
    LaunchedEffect(order) {
        if (isStill) return@LaunchedEffect
        last = BottleDarkroom.develop(order) ?: last
        opacity.animateTo(1f, tween(200, easing = LinearOutSlowInEasing))
    }
    val scale = height / 300.dp
    val image = remember(picture) { picture?.asImageBitmap() }
    Box(modifier.size(width = style.canvasWidth.dp * scale, height = height).clearAndSetSemantics {}) {
        if (image != null) {
            // The glass sits on its background like an object, not a sticker.
            val drop = 4.dp * max(scale, 0.5f)
            if (shadow) {
                Image(
                    image, null, Modifier.fillMaxSize().offset(y = drop).graphicsLayer { alpha = 0.35f * opacity.value }.blur(drop, BlurredEdgeTreatment.Unbounded),
                    contentScale = ContentScale.FillBounds, colorFilter = ColorFilter.tint(Color.Black),
                )
            }
            Image(image, null, Modifier.fillMaxSize().graphicsLayer { alpha = opacity.value }, contentScale = ContentScale.FillBounds)
        }
    }
}

/** What a wine's label says. */
fun Wine.labelText(): LabelText = LabelText(domain, name, vintage, appellation, classification, bottleStyle.kind)

/** The dark tinted ground a bottle stands on, after the wine's colour. */
@Composable
fun BottleBackdrop(type: BeverageType, color: WineColor?, modifier: Modifier = Modifier) {
    val (center, edge) = when {
        type != BeverageType.WINE -> Color(0xFF5A3A1E) to Color(0xFF170D05)
        color == WineColor.WHITE -> Color(0xFF6B5A24) to Color(0xFF1C1606)
        color == WineColor.ROSE -> Color(0xFF6E3440) to Color(0xFF1F0B10)
        else -> Color(0xFF5A1622) to Color(0xFF16060A)
    }
    Canvas(modifier.fillMaxSize()) {
        ellipticalGradient(listOf(0f to center, 1f to edge), Offset(size.width / 2, size.height * 0.3f), size.width * 0.8f, size.height * 0.8f)
    }
}

/** `EllipticalGradient`: a radial gradient of two radii, over the whole drawing. */
fun DrawScope.ellipticalGradient(stops: List<Pair<Float, Color>>, center: Offset, radiusX: Float, radiusY: Float) {
    if (radiusX <= 0 || radiusY <= 0) return
    val squash = radiusY / radiusX
    withTransform({ scale(1f, squash, center) }) {
        val top = center.y - center.y / squash
        val bottom = center.y + (size.height - center.y) / squash
        drawRect(Brush.radialGradient(*stops.toTypedArray(), center = center, radius = radiusX), Offset(0f, top), Size(size.width, bottom - top))
    }
}

@Preview
@Composable
private fun BottleArtworkPreview() = PreviewSurface {
    val wine = Wine("1", "Clos des Ducs", color = WineColor.RED, domain = "Marquis d'Angerville", vintage = 2018, appellation = "Volnay")
    Box(Modifier.size(240.dp, 320.dp), contentAlignment = Alignment.Center) {
        BottleBackdrop(wine.beverageType, wine.color)
        BottleArtwork(wine.bottleStyle, wine.labelText(), 260.dp)
    }
}
