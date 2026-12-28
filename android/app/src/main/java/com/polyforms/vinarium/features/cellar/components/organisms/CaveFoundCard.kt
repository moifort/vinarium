package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveCard
import com.polyforms.vinarium.features.cellar.CaveRails
import com.polyforms.vinarium.features.cellar.CaveSearch
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.CellarStock
import com.polyforms.vinarium.features.cellar.SlotTarget
import com.polyforms.vinarium.features.cellar.components.molecules.PositionStrip
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.PriceTag
import com.polyforms.vinarium.shared.components.atoms.PriceTagContent
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import kotlin.math.roundToInt

/** The picture is a little wider than tall. */
private fun artHeight(width: Dp): Dp = (width.value / 1.18f).roundToInt().dp

/**
 * A wine the cave's search found, or the free slot it asked for: the label close up, and under it one
 * line per cellar holding it, its slots above the cellar's name and the cellar drawn small beside
 * them. A large reserve is drawn across the card; its line unfolds the card into the reserve's map
 * (`CaveFoundCard.swift`).
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun CaveFoundCard(
    found: CaveRails.Found,
    width: Dp,
    modifier: Modifier = Modifier,
    onUnfold: (cellarID: String) -> Unit,
    onTakeOut: (bottleID: String) -> Unit,
    onFill: (SlotTarget) -> Unit,
    onOpen: (bottleID: String) -> Unit,
) {
    val size = DpSize(width, artHeight(width))
    Column(modifier.width(width).clip(RoundedCornerShape(16.dp)).background(Vinarium.colors.secondaryBackground)) {
        when (val content = found.content) {
            is CaveRails.Content.Bottle -> BottleMenu({ onTakeOut(content.bottleID) }) { openMenu ->
                Box(
                    Modifier.size(size).combinedClickable(onLongClickLabel = L("Sortir de la cave"), onLongClick = openMenu) { onOpen(content.bottleID) }
                        .clearAndSetSemantics { contentDescription = content.card.spoken },
                ) {
                    CaveCardArt(content.card, size)
                    CaveCardCaption(content.card, Modifier.align(Alignment.BottomStart).padding(start = 12.dp, end = 10.dp, bottom = 10.dp))
                    content.card.price?.let { PriceTag(PriceTagContent.Price(it), Modifier.align(Alignment.TopEnd).padding(11.dp), compact = true) }
                }
            }
            is CaveRails.Content.Free -> CaveFreeSlotCard(null, content.target.label, size = size, cornerRadius = 0.dp) { onFill(content.target) }
        }
        found.lines.forEachIndexed { index, line ->
            if (index > 0) VinariumDivider(Modifier.padding(horizontal = 12.dp))
            Line(line) { onUnfold(line.stock.id) }
        }
    }
}

@Composable
private fun Line(line: CaveRails.Found.Line, onUnfold: () -> Unit) {
    // The bottles standing on no slot are counted aloud: nothing else says how many.
    val loose = line.stock.count - line.slots.size
    val spoken = (listOf(line.stock.name) + line.stock.positions + if (loose > 0) listOf(L("%lld bouteilles", loose)) else emptyList()).joinToString(", ")
    val hasTags = line.cased > 0 || line.stock.positions.isNotEmpty()
    val words = @Composable { modifier: Modifier ->
        Column(modifier, Arrangement.spacedBy(5.dp)) {
            if (hasTags) PositionStrip(line.stock.positions, cased = line.cased)
            Text(line.stock.name, style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold, letterSpacing = (-0.4).sp), color = Vinarium.colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
    if (line.stock.plan is CellarStock.Plan.Zones) Column(
        Modifier.fillMaxWidth().then(if (line.reserve != null) Modifier.clickable(onClickLabel = L("Déplier la réserve"), onClick = onUnfold) else Modifier)
            .semantics(mergeDescendants = true) { contentDescription = spoken }.padding(12.dp),
        Arrangement.spacedBy(8.dp),
    ) {
        words(Modifier.fillMaxWidth())
        CellarPlan(line.stock.plan, size = CellarPlanSize.WIDE)
    } else Row(
        Modifier.fillMaxWidth().padding(12.dp).clearAndSetSemantics { contentDescription = spoken },
        Arrangement.spacedBy(8.dp), if (hasTags) Alignment.Top else Alignment.CenterVertically,
    ) {
        words(Modifier.weight(1f))
        CellarPlan(line.stock.plan, size = CellarPlanSize.LIST)
    }
}

@Preview
@Composable
private fun CaveFoundCardPreview() = PreviewSurface {
    val rails = CaveRails.of(CellarFixtures.wines.map(CaveCard::of), CellarFixtures.cellars, null, freeOnly = false, knowsFreeSlots = true, CaveSearch(text = "pavillon"))
    CaveFoundCard(rails.results!!.first(), 175.dp, Modifier.padding(16.dp), {}, {}, {}) {}
}
