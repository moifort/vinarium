package com.polyforms.vinarium.shared.components.atoms

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.glass

/** A bar's round button: its icon alone, its title for TalkBack. */
@Composable
fun ToolbarIconButton(title: String, symbol: String, destructive: Boolean = false, enabled: Boolean = true, onClick: () -> Unit) {
    val colors = Vinarium.colors
    val tint = if (destructive) colors.red else colors.label
    Box(
        Modifier.size(44.dp).clip(CircleShape).glass().clickable(enabled, role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(Symbol(symbol), title, Modifier.size(22.dp), tint = if (enabled) tint else tint.copy(alpha = 0.4f))
    }
}

/** A `ToolbarItemGroup`: several buttons in one glass capsule. */
@Composable
fun ToolbarGroup(content: @Composable RowScope.() -> Unit) =
    Row(Modifier.height(44.dp).clip(CircleShape).glass().padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically, content = content)

/** A button of a [ToolbarGroup]; `selected`, in the accent. */
@Composable
fun ToolbarGroupButton(title: String, symbol: String, selected: Boolean = false, onClick: () -> Unit) {
    Box(
        Modifier.size(40.dp, 44.dp).semantics { this.selected = selected }.clickable(role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) { Icon(Symbol(symbol), title, Modifier.size(21.dp), tint = if (selected) Vinarium.colors.accent else Vinarium.colors.label) }
}

@Preview
@Composable
private fun ToolbarIconButtonPreview() = PreviewSurface {
    Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        ToolbarIconButton("Retour", "chevron.left") {}
        ToolbarIconButton("Fermer", "xmark", enabled = false) {}
    }
}
