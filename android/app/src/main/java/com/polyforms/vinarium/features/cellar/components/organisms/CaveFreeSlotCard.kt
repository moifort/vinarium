package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * A free slot on a cave rail, the size of the bottles beside it: a faint outline of a bottle in cool
 * glass, its column, and a plus that says it can be filled (`CaveFreeSlotCard.swift`).
 */
@Composable
fun CaveFreeSlotCard(
    /** The column ("02"), or the run of free slots a reserve gathers ("C08–42"); null when the slot is read under the card. */
    tag: String?,
    /** What TalkBack reads: "A02". */
    spokenPosition: String,
    modifier: Modifier = Modifier,
    size: DpSize = DpSize(CaveRail.width, CaveRail.height),
    cornerRadius: Dp = 16.dp,
    onTap: () -> Unit,
) {
    val isDark = Vinarium.colors.isDark
    val ink = freeSlotInk
    val spoken = L("Emplacement libre %@", spokenPosition)
    Box(modifier.size(size).clip(RoundedCornerShape(cornerRadius)).clickable(role = Role.Button, onClick = onTap).clearAndSetSemantics {
        contentDescription = spoken
        role = Role.Button
        onClick { onTap(); true }
    }) {
        FreeSlotArt(FreeSlotFraming.CARD)
        Row(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(start = 12.dp, end = 9.dp, bottom = 8.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
            Text(L("Place libre"), Modifier.weight(1f), style = Vinarium.type.footnote.copy(fontWeight = FontWeight.SemiBold), color = ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Box(Modifier.size(26.dp).background(freeSlotPlus, CircleShape).border(0.7.dp, Color.White.copy(alpha = if (isDark) 0.32f else 0.8f), CircleShape), contentAlignment = Alignment.Center) {
                Icon(Symbol("plus"), null, Modifier.size(17.dp), tint = ink)
            }
        }
        if (tag != null) SlotTag(
            BottlePlace.Slot(tag), Modifier.align(Alignment.TopEnd).padding(9.dp).background(Color.White.copy(alpha = if (isDark) 0.06f else 0.22f), RoundedCornerShape(4.dp)),
            SlotTagSize.DENSE, ink = ink,
        )
    }
}

/** The one way into a cellar without slots, drawn as the free slots are: nothing to choose, the bottle goes in. */
@Composable
fun OpenCellarCard(cellarName: String, modifier: Modifier = Modifier, onTap: () -> Unit) {
    val ink = freeSlotInk
    Box(modifier.fillMaxWidth().height(IntrinsicSize.Min).heightIn(min = 64.dp).clip(RoundedCornerShape(16.dp)).clickable(role = Role.Button, onClick = onTap), contentAlignment = Alignment.CenterStart) {
        FreeSlotArt(FreeSlotFraming.BAND)
        Row(Modifier.fillMaxWidth().padding(start = 18.dp, end = 14.dp, top = 10.dp, bottom = 10.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
            Text(L("Ranger dans %@", cellarName), Modifier.weight(1f), style = Vinarium.type.headline, color = ink, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Box(Modifier.size(30.dp).background(freeSlotPlus, CircleShape), contentAlignment = Alignment.Center) { Icon(Symbol("plus"), null, Modifier.size(20.dp), tint = ink) }
        }
    }
}

@Preview
@Composable
private fun CaveFreeSlotCardPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), Arrangement.spacedBy(10.dp)) {
        CaveFreeSlotCard("C08–42", "C08") {}
        OpenCellarCard("Placard") {}
    }
}
