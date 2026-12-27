package com.polyforms.vinarium.shared.components.atoms

import androidx.compose.foundation.background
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
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.glass
import kotlinx.coroutines.launch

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

/**
 * `AsyncToolbarButton`: the white check on the accent that confirms a sheet. A ring takes its place
 * while [action] runs, which goes to its end even once the sheet is left.
 */
@Composable
fun ConfirmButton(title: String, enabled: Boolean = true, symbol: String = "checkmark", action: suspend () -> Unit) {
    val colors = Vinarium.colors
    var isRunning by remember { mutableStateOf(false) }
    Box(
        Modifier.size(44.dp).clip(CircleShape).background(if (enabled) colors.accent else colors.fill)
            .clickable(enabled && !isRunning, role = Role.Button) {
                isRunning = true
                accountScope.launch { try { action() } finally { isRunning = false } }
            },
        contentAlignment = Alignment.Center,
    ) {
        if (isRunning) CircularProgressIndicator(Modifier.size(20.dp).semantics { contentDescription = title }, color = Color.White, strokeWidth = 2.dp)
        else Icon(Symbol(symbol), title, Modifier.size(24.dp), tint = if (enabled) Color.White else colors.tertiaryLabel)
    }
}

@Preview
@Composable
private fun ToolbarIconButtonPreview() = PreviewSurface {
    Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        ToolbarIconButton("Retour", "chevron.left") {}
        ToolbarIconButton("Fermer", "xmark", enabled = false) {}
        ConfirmButton("Confirmer") {}
    }
}
