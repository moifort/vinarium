package com.polyforms.vinarium.shared.platform

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.wines.tint
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** One entry of a menu, as SwiftUI's `Button(title, systemImage:)` inside a `Menu`. */
sealed interface MenuEntry {
    data class Item(
        val title: String,
        val symbol: String? = null,
        val destructive: Boolean = false,
        val checked: Boolean? = null,
        /** A second, quieter line under the title, as a SwiftUI menu row draws its subtitle. */
        val subtitle: String? = null,
        /** Drawn but idle: a choice already made, as a SwiftUI button `.disabled`. */
        val enabled: Boolean = true,
        /** The symbol's own colour. */
        val tint: Color? = null,
        /** False keeps the menu open for a second tap, as SwiftUI's `.menuActionDismissBehavior(.disabled)`. */
        val dismisses: Boolean = true,
        val action: () -> Unit,
    ) : MenuEntry

    data object Divider : MenuEntry

    /** A section's title over its entries, as a SwiftUI `Section("Livre")` inside a `Menu`. */
    data class Header(val title: String) : MenuEntry
}

/**
 * The entries of a menu, drawn in a dropdown. As iOS's menus, the checkmark column exists only
 * while some entry is checked, and then for every entry: the titles always share one left edge,
 * whether the menu is a picker or a list of actions holding one unchecked toggle.
 */
@Composable
fun MenuEntries(entries: List<MenuEntry>, expanded: Boolean, onDismiss: () -> Unit) {
    val checkColumn = entries.any { it is MenuEntry.Item && it.checked == true }
    DropdownMenu(expanded, onDismiss, containerColor = Vinarium.colors.secondaryGroupedBackground) {
        entries.forEach { entry ->
            when (entry) {
                MenuEntry.Divider -> HorizontalDivider(color = Vinarium.colors.separator)
                is MenuEntry.Header -> Text(
                    entry.title,
                    style = Vinarium.type.footnote,
                    color = Vinarium.colors.secondaryLabel,
                    modifier = Modifier.padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 4.dp),
                )
                is MenuEntry.Item -> DropdownMenuItem(
                    text = {
                        Column {
                            Text(entry.title, color = if (entry.destructive) Vinarium.colors.red else Vinarium.colors.label)
                            entry.subtitle?.let { Text(it, style = Vinarium.type.footnote, color = Vinarium.colors.secondaryLabel) }
                        }
                    },
                    leadingIcon = if (checkColumn) {
                        { Icon(Symbol("checkmark"), null, Modifier.size(18.dp), tint = if (entry.checked == true) Vinarium.colors.label else Color.Transparent) }
                    } else {
                        null
                    },
                    trailingIcon = entry.symbol?.let { symbol ->
                        { Icon(Symbol(symbol), null, Modifier.size(20.dp), tint = entry.tint ?: if (entry.destructive) Vinarium.colors.red else Vinarium.colors.label) }
                    },
                    enabled = entry.enabled,
                    onClick = {
                        if (entry.dismisses) onDismiss()
                        entry.action()
                    },
                )
            }
        }
    }
}

/** A round glass toolbar button that opens a menu: the `…` of a page. */
@Composable
fun ToolbarMenuButton(title: String, symbol: String, entries: List<MenuEntry>, modifier: Modifier = Modifier) {
    var expanded by remember { mutableStateOf(false) }
    Box(modifier) {
        ToolbarIconButton(title, symbol) { expanded = true }
        MenuEntries(entries, expanded) { expanded = false }
    }
}

@Preview
@Composable
private fun ToolbarMenuButtonPreview() = PreviewSurface { ToolbarMenuButton("Plus", "ellipsis", emptyList()) }
