package com.polyforms.vinarium.features.search

import androidx.compose.runtime.Composable
import androidx.compose.runtime.staticCompositionLocalOf
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton

/** Opens the global search over the app, from the magnifier of any page; null in a preview. */
val LocalSearch = staticCompositionLocalOf<(() -> Unit)?> { null }

@Composable
fun SearchToolbarButton() {
    val present = LocalSearch.current
    ToolbarIconButton(L("Rechercher"), "magnifyingglass") { present?.invoke() }
}
