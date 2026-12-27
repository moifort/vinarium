package com.polyforms.vinarium.features.cellar.components.molecules

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.coerceAtMost
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.CaseLabel
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * A row of coordinates scrolling sideways. While some lie past the trailing edge, the edge fades out
 * over the tag it cuts; once scrolled, the leading edge does too (`PositionStrip.swift`).
 */
@Composable
fun PositionStrip(positions: List<String>, modifier: Modifier = Modifier, /** How many bottles stand beside the slots, in wine cases. */ cased: Int = 0) {
    val scroll = rememberScrollState()
    Row(
        modifier.graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
            drawContent()
            val fade = (28.dp.toPx() / size.width).coerceAtMost(0.5f)
            drawRect(
                Brush.horizontalGradient(
                    0f to if (scroll.value > 1) Color.Transparent else Color.Black, fade to Color.Black,
                    1 - fade to Color.Black, 1f to if (scroll.value < scroll.maxValue - 1) Color.Transparent else Color.Black,
                ),
                blendMode = BlendMode.DstIn,
            )
        }.horizontalScroll(scroll),
        Arrangement.spacedBy(3.dp), Alignment.CenterVertically,
    ) {
        for (position in positions) SlotTag(BottlePlace.Slot(position), size = SlotTagSize.DENSE, ink = Vinarium.colors.planLit)
        if (cased > 0) CaseLabel(L("%lld bouteilles", cased))
    }
}

@Preview(showBackground = true)
@Composable
private fun PositionStripPreview() = PreviewSurface { PositionStrip(listOf("A1", "C08–10", "M63–64", "X92"), Modifier.padding(16.dp).width(150.dp), cased = 6) }
