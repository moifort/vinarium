package com.polyforms.vinarium.features.scan.bottles.components.organisms

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.wines.WineDetail
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.shared.components.organisms.BottleArtwork

/** The column the bottles stand in; the lines between rows start after it. */
internal val BOTTLE_COLUMN = 49.dp

/** One bottle of the photo, drawn whole with its label. A squat decanter is drawn smaller rather than wider than its column. */
@Composable
fun ScannedBottle(look: WineDetail, height: Dp, modifier: Modifier = Modifier, maxWidth: Dp = Dp.Infinity) {
    val hero = remember(look) { WineDetailContent.Hero.of(look) }
    // Its canvas is wider than its column, and may be: only the glass counts.
    BottleArtwork(hero.style, hero.text, minOf(height, maxWidth / (hero.style.outline.width() / 300f)), modifier.wrapContentWidth(unbounded = true))
}

/** The first bottles of the batch side by side, one per wine, standing in the landscape. */
@Composable
fun ScannedBottleStack(looks: List<WineDetail>, height: Dp, modifier: Modifier = Modifier) = Row(modifier, Arrangement.spacedBy(3.dp), Alignment.Bottom) {
    looks.take(5).forEachIndexed { index, look ->
        Box(Modifier.width(58.dp), Alignment.BottomCenter) { ScannedBottle(look, if (index % 2 == 0) height else height * 0.86f, maxWidth = 60.dp) }
    }
}

@Preview
@Composable
private fun ScannedBottleStackPreview() = PreviewSurface { ScannedBottleStack(BottleScanFixtures.mixed.map { it.look }, 165.dp) }
