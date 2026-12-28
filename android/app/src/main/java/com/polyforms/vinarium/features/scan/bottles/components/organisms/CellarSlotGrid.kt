package com.polyforms.vinarium.features.scan.bottles.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.SlotTarget
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

private val SPACING = 7.dp
private val WIDE_CELL = 50.dp

/** The most columns that keep a slot wide enough for a finger. */
private const val FITTING_COLUMNS = 6

/** "A2" written "A02", so the slots of a grid line up. */
val String.paddedSlot: String get() = SlotTarget.label(takeWhile(Char::isLetter), dropWhile(Char::isLetter).toIntOrNull() ?: 0)

/** Every slot of a cellar as it stands: the free ones to tap, a dot where a bottle is. A cellar wider than the screen scrolls sideways, opened on the slot chosen. */
@Composable
fun CellarSlotGrid(/** Row by row, as "A2". */ slots: List<List<String>>, free: Set<String>, selected: String?, modifier: Modifier = Modifier, onSelect: (String) -> Unit) {
    if ((slots.firstOrNull()?.size ?: 0) <= FITTING_COLUMNS) {
        Column(modifier.fillMaxWidth(), Arrangement.spacedBy(SPACING)) {
            for (row in slots) Row(horizontalArrangement = Arrangement.spacedBy(SPACING)) { for (slot in row) Cell(slot, slot in free, slot == selected, Modifier.weight(1f)) { onSelect(slot) } }
        }
        return
    }
    BoxWithConstraints(modifier.fillMaxWidth()) {
        val step = with(LocalDensity.current) { (WIDE_CELL + SPACING).toPx() }
        fun offset(slot: String?) = ((slots.firstNotNullOfOrNull { row -> row.indexOf(slot).takeIf { it >= 0 } } ?: 0) * step - (constraints.maxWidth - step) / 2).toInt().coerceAtLeast(0)
        val scroll = rememberScrollState(offset(selected))
        // Another bottle, another cellar: the slot offered is brought back in sight.
        LaunchedEffect(free) { scroll.animateScrollTo(offset(selected)) }
        Column(Modifier.horizontalScroll(scroll), Arrangement.spacedBy(SPACING)) {
            for (row in slots) Row(horizontalArrangement = Arrangement.spacedBy(SPACING)) { for (slot in row) Cell(slot, slot in free, slot == selected, Modifier.width(WIDE_CELL)) { onSelect(slot) } }
        }
    }
}

@Composable
private fun Cell(slot: String, isFree: Boolean, isSelected: Boolean, modifier: Modifier, onSelect: () -> Unit) {
    val colors = Vinarium.colors
    if (!isFree) return Box(modifier.height(44.dp), Alignment.Center) { Box(Modifier.size(13.dp).background(colors.planSlot, CircleShape)) }
    val spoken = L("Position %@", slot)
    Box(
        modifier.heightIn(min = 44.dp).background(if (isSelected) colors.wineButton else colors.secondaryBackground, RoundedCornerShape(13.dp))
            .clearAndSetSemantics {
                contentDescription = spoken
                selected = isSelected
                role = Role.Button
                onClick { onSelect(); true }
            }.plainClickable(onClick = onSelect),
        Alignment.Center,
    ) {
        Text(
            slot.paddedSlot, style = TextStyle(fontSize = 14.sp, lineHeight = 18.sp, fontWeight = FontWeight.SemiBold, fontFamily = FontFamily.Monospace),
            color = if (isSelected) Color.White else colors.label, maxLines = 1,
        )
    }
}

@Preview
@Composable
private fun CellarSlotGridPreview() = PreviewSurface {
    Column(Modifier.padding(20.dp), Arrangement.spacedBy(24.dp)) {
        for (plan in listOf(BottleScanFixtures.plan, BottleScanFixtures.largePlan)) CellarSlotGrid(plan.slots, plan.slots.flatten().toSet() - plan.occupied, plan.firstFree) {}
    }
}
