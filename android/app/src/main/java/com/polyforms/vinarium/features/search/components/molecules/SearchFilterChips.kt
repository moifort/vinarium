package com.polyforms.vinarium.features.search.components.molecules

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.search.SearchFilters
import com.polyforms.vinarium.features.wines.WineStatusFilter
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The filters over the results. Colours and types add up; in the cellar and drunk exclude each other (`SearchFilterChips.swift`). */
@Composable
fun SearchFilterChips(filters: SearchFilters, modifier: Modifier = Modifier, onChange: (SearchFilters) -> Unit) = Row(
    modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp),
) {
    for (color in WineColor.entries) Chip(color.label, "circle.fill", color in filters.colors, color.displayColor) { onChange(filters.copy(colors = filters.colors.toggled(color))) }
    Chip(L("J'aime"), "heart.fill", filters.isFavorite) { onChange(filters.copy(isFavorite = !filters.isFavorite)) }
    for ((status, label) in listOf(WineStatusFilter.IN_CELLAR to L("En cave"), WineStatusFilter.CONSUMED to L("Bu"))) {
        Chip(label, status.icon, filters.status == status) { onChange(filters.copy(status = if (filters.status == status) WineStatusFilter.ALL else status)) }
    }
    Chip(L("Cadeaux"), "gift", filters.isGifted) { onChange(filters.copy(isGifted = !filters.isGifted)) }
    for (type in BeverageType.entries) Chip(type.label, type.icon, type in filters.types) { onChange(filters.copy(types = filters.types.toggled(type))) }
}

private fun <T> Set<T>.toggled(item: T): Set<T> = if (item in this) this - item else this + item

@Composable
private fun Chip(label: String, symbol: String, isOn: Boolean, tint: Color = Vinarium.colors.accent, onTap: () -> Unit) = Row(
    Modifier.clip(CircleShape).background(if (isOn) tint.copy(alpha = 0.2f) else Vinarium.colors.secondaryFill).border(1.dp, if (isOn) tint else Color.Transparent, CircleShape)
        .toggleable(isOn, role = Role.Checkbox) { onTap() }.padding(horizontal = 12.dp, vertical = 7.dp),
    Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
) {
    val ink = if (isOn) tint else Vinarium.colors.label
    Icon(Symbol(symbol), null, Modifier.size(18.dp), tint = ink)
    Text(label, style = Vinarium.type.subheadline, color = ink, maxLines = 1)
}

@Preview(showBackground = true)
@Composable
private fun SearchFilterChipsPreview() = PreviewSurface { SearchFilterChips(SearchFilters(colors = setOf(WineColor.RED), isFavorite = true), Modifier.padding(vertical = 8.dp)) {} }
