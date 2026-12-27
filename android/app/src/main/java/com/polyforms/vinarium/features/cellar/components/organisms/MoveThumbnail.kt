package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveCard
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.components.molecules.CellarCountTag
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.styles.Vinarium

enum class MoveRing {
    /** The bottle being moved. */
    MOVED,

    /** The free slot to fill. */
    TARGET;

    val color: Color
        @Composable @ReadOnlyComposable get() = if (this == MOVED) Vinarium.colors.planLit else if (Vinarium.colors.isDark) Color(0xFF5B93AD) else Color(0xFF8FB9CF)
}

object MoveThumbnail {
    val radius = 12.dp
}

/** A slot of the cellar a bottle moves in: the bottle close up and its column, nothing else (`MoveThumbnail.swift`). */
@Composable
fun MoveThumbnail(
    /** Null for a free slot. */
    look: CaveCard?,
    /** The column ("02"), null for a bottle without a slot. */
    column: String?,
    size: DpSize,
    modifier: Modifier = Modifier,
    /** How many bottles of the wine stand there, without a slot. */
    count: Int = 1,
    ring: MoveRing? = null,
) {
    val isDark = Vinarium.colors.isDark
    val around = ring?.color
    Box(
        modifier.size(size).drawBehind {
            if (around == null) return@drawBehind
            val (out, line) = 4.dp.toPx() to 2.5.dp.toPx()
            val inset = out - line / 2
            drawRoundRect(around, Offset(-inset, -inset), Size(this.size.width + 2 * inset, this.size.height + 2 * inset), CornerRadius((MoveThumbnail.radius + 4.dp).toPx() - line / 2), Stroke(line))
        }.clip(RoundedCornerShape(MoveThumbnail.radius)).clearAndSetSemantics {},
    ) {
        if (look != null) CaveCardArt(look, size, framing = CaveFraming.THUMBNAIL) else FreeSlotArt(FreeSlotFraming.THUMBNAIL)
        val corner = Modifier.align(Alignment.TopEnd).padding(4.dp)
        if (look != null && count > 1) CellarCountTag(count, corner)
        else if (column != null) SlotTag(
            BottlePlace.Slot(column),
            corner.background(if (look == null) Color.White.copy(alpha = if (isDark) 0.07f else 0.3f) else if (isDark) Color.Black.copy(alpha = 0.6f) else Color.White.copy(alpha = 0.86f), RoundedCornerShape(4.dp)),
            SlotTagSize.DENSE, ink = if (look == null) freeSlotInk else if (isDark) Color.White else Color(0xFF68182F),
        )
    }
}

@Preview
@Composable
private fun MoveThumbnailPreview() = PreviewSurface {
    val look = CaveCard.of(CellarFixtures.wines[0])
    Row(Modifier.padding(16.dp), Arrangement.spacedBy(12.dp)) {
        MoveThumbnail(look, "01", DpSize(56.dp, 72.dp), ring = MoveRing.MOVED)
        MoveThumbnail(look, null, DpSize(56.dp, 72.dp), count = 3)
        MoveThumbnail(null, "02", DpSize(56.dp, 72.dp), ring = MoveRing.TARGET)
    }
}
