package com.polyforms.vinarium.shared.components.atoms

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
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

@Preview
@Composable
private fun ToolbarIconButtonPreview() = PreviewSurface {
    Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        ToolbarIconButton("Retour", "chevron.left") {}
        ToolbarIconButton("Fermer", "xmark", enabled = false) {}
    }
}
