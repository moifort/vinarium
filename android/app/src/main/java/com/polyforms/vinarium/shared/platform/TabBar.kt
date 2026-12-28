package com.polyforms.vinarium.shared.platform

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

data class TabItem<T>(val id: T, val label: String, val symbol: String)

/** The iOS tab bar: a floating capsule of tabs, and one entry detached at its end. */
@Composable
fun <T> FloatingTabBar(
    tabs: List<TabItem<T>>,
    selected: T,
    onSelect: (T) -> Unit,
    trailing: TabItem<T>,
    onTrailing: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = Vinarium.colors
    Row(
        modifier.fillMaxWidth().navigationBarsPadding().padding(horizontal = 20.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            Modifier.weight(1f).shadow(8.dp, CircleShape).background(colors.secondaryGroupedBackground, CircleShape).padding(4.dp),
        ) {
            tabs.forEach { tab ->
                val isSelected = tab.id == selected
                val tint = if (isSelected) colors.accent else colors.label
                Column(
                    Modifier
                        .weight(1f)
                        .clip(CircleShape)
                        .background(if (isSelected) colors.tertiaryFill else colors.secondaryGroupedBackground)
                        .selectable(isSelected, role = Role.Tab) { onSelect(tab.id) }
                        .padding(vertical = 7.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Icon(Symbol(tab.symbol), null, Modifier.size(24.dp), tint = tint)
                    Text(tab.label, style = Vinarium.type.caption2, color = tint, maxLines = 1)
                }
            }
        }
        Box(
            Modifier
                .shadow(8.dp, CircleShape)
                .size(60.dp)
                .clip(CircleShape)
                .background(colors.secondaryGroupedBackground)
                .clickable(role = Role.Button, onClick = onTrailing),
            contentAlignment = Alignment.Center,
        ) { Icon(Symbol(trailing.symbol), trailing.label, Modifier.size(28.dp), tint = colors.label) }
    }
}

@Preview
@Composable
private fun FloatingTabBarPreview() = PreviewSurface {
    val tabs = listOf(TabItem(0, "Accueil", "tab.home.fill"), TabItem(1, "Cave", "tab.cellar.fill"))
    FloatingTabBar(tabs, 0, {}, TabItem(2, "Ajouter", "tab.add.fill"), {})
}
