package com.polyforms.vinarium.features.wines.components.molecules

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.WinesShowcase
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.shared.components.organisms.BottleArtwork
import com.polyforms.vinarium.shared.components.organisms.labelText

/**
 * A bottle leaning to the right, turned around its label, which lands on ([x], [y]) of the box it is
 * in: the framing of the home's cards, for cards of other shapes.
 */
@Composable
fun BoxScope.TiltedBottle(bottle: WinesShowcase.Bottle, height: Dp, x: Dp, y: Dp, angle: Float = 12f) {
    val style = remember(bottle) { bottle.style }
    val label = style.labelCenter
    val scale = height / 300.dp
    BottleArtwork(
        style, remember(bottle) { bottle.labelText }, height,
        Modifier.align(Alignment.TopStart)
            // Taller than the card it stands in: measured whole, the card cuts it.
            .wrapContentSize(Alignment.TopStart, unbounded = true)
            .offset(x - label.x.dp * scale, y - label.y.dp * scale)
            .graphicsLayer {
                transformOrigin = TransformOrigin(label.x / style.canvasWidth, label.y / 300f)
                rotationZ = angle
            },
        legible = true,
    )
}

@Preview
@Composable
private fun TiltedBottlePreview() = PreviewSurface { Box(Modifier.size(170.dp)) { TiltedBottle(WinesShowcaseFixtures.pierrelles, 413.dp, 85.dp, 66.dp) } }
