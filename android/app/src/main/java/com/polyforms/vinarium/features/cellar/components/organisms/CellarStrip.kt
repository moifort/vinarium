package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The household's cellars, for the one shown to be picked, or all of them (`CellarStrip.swift`). */
@Composable
fun CellarStrip(cellars: List<CellarSummary>, selected: String?, modifier: Modifier = Modifier, /** All of them can be picked at once. */ offersAll: Boolean = true, onSelect: (String?) -> Unit) {
    val state = rememberLazyListState()
    val shown = cellars.firstOrNull { it.id == selected }?.id
    val index = if (shown == null) 0 else cellars.indexOfFirst { it.id == shown } + if (offersAll) 1 else 0
    // A section's title can change the selection too: the strip follows it.
    LaunchedEffect(index) {
        val visible = state.layoutInfo.visibleItemsInfo.firstOrNull { it.index == index }
        val end = state.layoutInfo.viewportEndOffset
        if (visible == null || visible.offset < 0 || visible.offset + visible.size > end) state.animateScrollToItem(index)
    }
    LazyRow(modifier.fillMaxWidth(), state, PaddingValues(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(7.dp)) {
        if (offersAll) item(key = "") { Chip(L("Tout"), null, shown == null) { onSelect(null) } }
        items(cellars, key = { it.id }) { cellar -> Chip(cellar.displayName, cellar.symbol, cellar.id == shown) { onSelect(cellar.id) } }
    }
}

@Composable
private fun Chip(title: String, symbol: String?, isSelected: Boolean, onSelect: () -> Unit) {
    val ink = if (isSelected) Vinarium.colors.background else Vinarium.colors.label
    Box(Modifier.heightIn(min = 44.dp).selectable(isSelected, remember { MutableInteractionSource() }, null, role = Role.Tab) { if (!isSelected) onSelect() }, contentAlignment = Alignment.Center) {
        Row(
            Modifier.widthIn(max = 328.dp).heightIn(min = 34.dp).background(if (isSelected) Vinarium.colors.label else Vinarium.colors.secondaryFill, CircleShape).padding(horizontal = 13.dp, vertical = 6.dp),
            Arrangement.spacedBy(5.dp), Alignment.CenterVertically,
        ) {
            if (symbol != null) Icon(Symbol(symbol), null, Modifier.size(17.dp), tint = ink)
            Text(title, style = Vinarium.type.subheadline.copy(fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium), color = ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun CellarStripPreview() = PreviewSurface { CellarStrip(CellarFixtures.cellars.take(2) + CellarFixtures.cupboard, "garage") {} }
