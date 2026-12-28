package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveRails
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The line under the cave's search field: the free slots, counted and shown alone at a tap. Nothing to count, no line. */
@Composable
fun CaveToolsLine(slots: CaveRails.FreeSlots, freeOnly: Boolean, modifier: Modifier = Modifier, onChange: (Boolean) -> Unit) {
    val style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold)
    when (slots) {
        CaveRails.FreeSlots.Uncounted -> Unit
        CaveRails.FreeSlots.Full -> Box(modifier.heightIn(min = 44.dp), contentAlignment = Alignment.CenterStart) { Text(L("Cave pleine"), style = style, color = Vinarium.colors.secondaryLabel) }
        is CaveRails.FreeSlots.Count -> Row(
            modifier.heightIn(min = 44.dp).toggleable(freeOnly, remember { MutableInteractionSource() }, null, role = Role.Checkbox, onValueChange = onChange),
            Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
        ) {
            Icon(Symbol(if (freeOnly) "checkmark.circle.fill" else "circle"), null, Modifier.size(26.dp).offset(x = (-2).dp), tint = if (freeOnly) Vinarium.colors.accent else Vinarium.colors.secondaryLabel)
            Text(L("%lld places libres", slots.count), style = style, color = Vinarium.colors.label)
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun CaveToolsLinePreview() = PreviewSurface {
    Column(Modifier.padding(16.dp)) {
        CaveToolsLine(CaveRails.FreeSlots.Count(2691), false) {}
        CaveToolsLine(CaveRails.FreeSlots.Count(12), true) {}
        CaveToolsLine(CaveRails.FreeSlots.Full, false) {}
    }
}
