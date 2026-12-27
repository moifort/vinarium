package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.BlurredEdgeTreatment
import androidx.compose.ui.draw.blur
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.coerceAtMost
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.features.wines.WineDetailFixtures
import com.polyforms.vinarium.shared.components.organisms.BottleArtwork
import com.polyforms.vinarium.shared.components.organisms.VineyardLayout
import com.polyforms.vinarium.shared.components.organisms.VineyardPhoto
import com.polyforms.vinarium.shared.platform.Sheet

/** The head of a bottle's page: its landscape and the bottle standing in it. The wine's page and the page checked after a scan share it, each at its own height. */
@Composable
fun WineHeroScene(
    hero: WineDetailContent.Hero,
    height: Dp,
    bottleHeight: Dp,
    /** Where the bottle's top stands, below the top of the landscape. */
    bottleTop: Dp,
    modifier: Modifier = Modifier,
) {
    Box(modifier.fillMaxWidth().height(height)) {
        VineyardPhoto(hero.photo, VineyardLayout.Sheet, Modifier.fillMaxSize())
        Box(
            Modifier.align(Alignment.TopCenter).padding(top = bottleTop + bottleHeight - 9.dp).size((bottleHeight * 0.6f).coerceAtMost(150.dp), 13.dp)
                .blur(5.dp, BlurredEdgeTreatment.Unbounded).background(Color(0xFF180716).copy(alpha = 0.8f), CircleShape),
        )
        BottleArtwork(hero.style, hero.text, bottleHeight, Modifier.align(Alignment.TopCenter).padding(top = bottleTop))
    }
}

@Preview
@Composable
private fun WineHeroScenePreview() = PreviewSurface { WineHeroScene(WineDetailFixtures.complete.hero, 419.dp, 292.dp, 68.dp) }
