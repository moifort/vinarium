package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveCard
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.CaseLabel
import com.polyforms.vinarium.shared.components.atoms.PriceTag
import com.polyforms.vinarium.shared.components.atoms.PriceTagContent
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry

object CaveRail {
    val width = 166.dp
    val height = 110.dp
}

/**
 * One wine as a compact card on a cave rail: the bottle framed close on the left, the bordered tag of
 * its slot in the top trailing corner and the small red price tag to its left. No quantity is drawn,
 * only spoken (`CaveRailCard.swift`).
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun CaveRailCard(
    card: CaveCard,
    /** The column ("05") on a single-row rail, the slot ("C08") elsewhere, a run of neighbours in a large cellar. Null without slots. */
    position: String?,
    modifier: Modifier = Modifier,
    /** How many bottles stand there, for a card without a slot. */
    count: Int? = null,
    /** They stand in a wine case, beside the slots: the count takes the slot's corner. */
    isCase: Boolean = false,
    onTakeOut: () -> Unit,
    onOpen: () -> Unit,
) {
    val spoken = listOfNotNull(card.title, if (card.wine.isFavorite) L("Favori") else null, card.subtitle, position, card.price, if (count != null && count > 1) L("%lld bouteilles en cave", count) else null).joinToString(", ")
    BottleMenu(onTakeOut, modifier) { openMenu ->
        Box(
            Modifier.size(CaveRail.width, CaveRail.height).clip(RoundedCornerShape(16.dp)).combinedClickable(onLongClickLabel = L("Sortir de la cave"), onLongClick = openMenu, onClick = onOpen)
                .clearAndSetSemantics { contentDescription = spoken },
        ) {
            CaveCardArt(card, DpSize(CaveRail.width, CaveRail.height))
            CaveCardCaption(card, Modifier.align(Alignment.BottomStart).padding(start = 12.dp, end = 10.dp, bottom = 9.dp))
            Row(Modifier.align(Alignment.TopEnd).padding(9.dp), Arrangement.spacedBy(3.dp), Alignment.CenterVertically) {
                card.price?.let { PriceTag(PriceTagContent.Price(it), compact = true) }
                if (isCase && count != null) CaseLabel(L("%lld bouteilles", count)) else if (position != null) CardSlotTag(position)
            }
        }
    }
}

/** A slot over a wine's picture, on a veil that keeps it legible. */
@Composable
fun CardSlotTag(position: String, modifier: Modifier = Modifier) {
    val isDark = Vinarium.colors.isDark
    SlotTag(
        BottlePlace.Slot(position), modifier.background(if (isDark) Color.Black.copy(alpha = 0.32f) else Color.White.copy(alpha = 0.34f), RoundedCornerShape(4.dp)),
        SlotTagSize.DENSE, ink = if (isDark) Color.White else Color(0xFF68182F),
    )
}

/** What a long press on a bottle's card offers. */
@Composable
internal fun BottleMenu(onTakeOut: () -> Unit, modifier: Modifier = Modifier, content: @Composable (open: () -> Unit) -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    Box(modifier) {
        content { isOpen = true }
        MenuEntries(listOf(MenuEntry.Item(L("Sortir de la cave"), "arrow.up.circle", action = onTakeOut)), isOpen) { isOpen = false }
    }
}

/** A wine's name over its picture, its heart beside it. */
@Composable
fun CaveCardCaption(card: CaveCard, modifier: Modifier = Modifier, /** Beside the bottle rather than under it, on the unfolded reserve. */ isLarge: Boolean = false) {
    val type = Vinarium.type
    Column(modifier.fillMaxWidth(), Arrangement.spacedBy(2.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(
                card.title, Modifier.weight(1f, fill = false), style = (if (isLarge) type.title3 else type.subheadline).copy(fontWeight = FontWeight.SemiBold, letterSpacing = (-0.4).sp),
                color = Vinarium.colors.label, maxLines = if (isLarge) 2 else 1, overflow = TextOverflow.Ellipsis,
            )
            if (card.wine.isFavorite) Icon(Symbol("heart.fill"), null, Modifier.size(14.dp), tint = Vinarium.colors.red)
        }
        card.subtitle?.let {
            Text(it, style = (if (isLarge) type.subheadline else type.caption).copy(letterSpacing = (-0.2).sp), color = Vinarium.colors.label.copy(alpha = 0.84f), maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

/** The row index tab perched on the leading edge of a rail: flush with the screen's left border, rounded on the right. */
@Composable
fun CaveRowTab(label: String, modifier: Modifier = Modifier, ground: Color = Vinarium.colors.background) {
    val isDark = Vinarium.colors.isDark
    val ink = if (isDark) Color.White else Color(0xFF68182F)
    val shape = RoundedCornerShape(topEnd = 6.dp, bottomEnd = 6.dp)
    Box(
        modifier.shadow(3.dp, shape, ambientColor = Color.Black.copy(alpha = 0.4f), spotColor = Color.Black.copy(alpha = 0.4f)).background(ground, shape)
            .drawBehind {
                // Open on the left, where the tab meets the edge of the screen.
                val (half, corner) = 0.5.dp.toPx() to 6.dp.toPx()
                val path = Path().apply {
                    moveTo(0f, half)
                    lineTo(size.width - corner, half)
                    quadraticTo(size.width - half, half, size.width - half, corner)
                    lineTo(size.width - half, size.height - corner)
                    quadraticTo(size.width - half, size.height - half, size.width - corner, size.height - half)
                    lineTo(0f, size.height - half)
                }
                drawPath(path, ink.copy(alpha = if (isDark) 0.5f else 0.6f), style = Stroke(1.dp.toPx()))
            }
            .defaultMinSize(25.dp, 20.dp).padding(horizontal = 7.dp).clearAndSetSemantics {},
        contentAlignment = Alignment.Center,
    ) { Text(label, fontSize = 11.5.sp, lineHeight = 14.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace, letterSpacing = (-0.2).sp, color = ink, maxLines = 1) }
}

@Preview
@Composable
private fun CaveRailCardPreview() = PreviewSurface {
    val cards = CellarFixtures.wines.map(CaveCard::of)
    Column(Modifier.padding(vertical = 16.dp), Arrangement.spacedBy(10.dp)) {
        CaveRowTab("A")
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            CaveRailCard(cards[0], "C08–10", onTakeOut = {}) {}
            CaveRailCard(cards[2], null, count = 11, isCase = true, onTakeOut = {}) {}
        }
    }
}
