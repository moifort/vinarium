package com.polyforms.vinarium.features.wines.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.group
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.search.LocalSearch
import com.polyforms.vinarium.features.wines.WineGroup
import com.polyforms.vinarium.features.wines.WineListFilters
import com.polyforms.vinarium.features.wines.WineListMode
import com.polyforms.vinarium.features.wines.WineSort
import com.polyforms.vinarium.features.wines.WineStatusFilter
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.features.wines.components.molecules.WineListRow
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.components.atoms.ToolbarGroup
import com.polyforms.vinarium.shared.components.atoms.ToolbarGroupButton
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.molecules.EmptyState
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.platform.LargeTitlePage
import com.polyforms.vinarium.shared.platform.LoadMoreRow
import com.polyforms.vinarium.shared.platform.LoadingState
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry

/** The full list, its views and its filters in the bar (`WineListPage.swift`). */
@Composable
fun WineListPage(
    filters: WineListFilters,
    groups: List<WineGroup>,
    onFilters: (WineListFilters) -> Unit,
    onWine: (Wine) -> Unit,
    onBack: () -> Unit,
    onRefresh: suspend () -> Unit,
    hasMore: Boolean = false,
    isLoading: Boolean = false,
    loadMoreFailed: Boolean = false,
    loadFailed: Boolean = false,
    onPrefetch: (String) -> Unit = {},
    onLoadMore: suspend () -> Unit = {},
) {
    val colors = Vinarium.colors
    var areFiltersShown by remember { mutableStateOf(false) }
    LargeTitlePage(
        filters.mode.title, filters.mode.subtitle,
        leading = { ToolbarIconButton(L("Retour"), "chevron.left", onClick = onBack) },
        trailing = {
            ToolbarGroup {
                for (mode in WineListMode.entries) ToolbarGroupButton(mode.label, mode.icon, selected = mode == filters.mode) { onFilters(filters.turned(mode)) }
            }
            ToolbarGroup {
                Box {
                    ToolbarGroupButton(L("Filtrer"), "line.3.horizontal.decrease", selected = filters.isNarrowed) { areFiltersShown = true }
                    MenuEntries(filterEntries(filters, onFilters), areFiltersShown) { areFiltersShown = false }
                }
                val search = LocalSearch.current
                ToolbarGroupButton(L("Rechercher"), "magnifyingglass") { search?.invoke() }
            }
        },
        onRefresh = onRefresh,
    ) {
        if (groups.all { it.wines.isEmpty() }) {
            item {
                Box(Modifier.fillParentMaxHeight(0.7f)) {
                    // A failure must not pass for an empty list: nothing shows, and a pull tries again.
                    if (isLoading) LoadingState() else if (!loadFailed && !hasMore) NoWine(filters.mode)
                }
            }
            return@LargeTitlePage
        }
        for (group in groups) {
            item(key = "group-${group.label}") {
                Text(
                    group.label, Modifier.padding(horizontal = 36.dp).padding(top = 18.dp, bottom = 9.dp).semantics { heading() },
                    style = Vinarium.type.headline, color = colors.secondaryLabel,
                )
            }
            itemsIndexed(group.wines, key = { _, wine -> wine.id }) { index, wine ->
                LaunchedEffect(wine.id) { onPrefetch(wine.id) }
                val (top, bottom) = (if (index == 0) 26.dp else 0.dp) to (if (index == group.wines.lastIndex) 26.dp else 0.dp)
                Column(
                    Modifier.animateItem().padding(horizontal = 16.dp).clip(RoundedCornerShape(top, top, bottom, bottom)).background(colors.secondaryGroupedBackground)
                        .clickable { onWine(wine) },
                ) {
                    WineListRow(wine, Modifier.padding(horizontal = 20.dp, vertical = 14.dp))
                    if (index < group.wines.lastIndex) VinariumDivider(Modifier.padding(start = 42.dp, end = 20.dp))
                }
            }
        }
        if (hasMore && !loadMoreFailed) item(key = "more-${groups.sumOf { it.wines.size }}") { LoadMoreRow(L("Chargement de plus de vins"), onLoadMore) }
    }
}

@Composable
private fun NoWine(mode: WineListMode) = when (mode) {
    WineListMode.ALL -> EmptyState("wineglass", L("Aucun vin"), L("Aucun vin ne correspond à ce filtre"))
    WineListMode.FAVORITES -> EmptyState("heart", L("Aucun favori"), L("Ajoutez vos coups de cœur en favoris"))
    WineListMode.GIFTED -> EmptyState("gift", L("Aucun vin offert"), L("Les vins qu'on vous a offerts apparaîtront ici"))
    WineListMode.RECOMMENDED -> EmptyState("person.2.badge", L("Aucun vin conseillé"), L("Les vins conseillés par vos amis apparaîtront ici"))
}

private fun filterEntries(filters: WineListFilters, onFilters: (WineListFilters) -> Unit): List<MenuEntry> = buildList {
    add(MenuEntry.Header(L("Tri")))
    for (sort in WineSort.available(filters.mode)) add(MenuEntry.Item(sort.label, sort.icon, checked = sort == filters.sort) { onFilters(filters.copy(sort = sort)) })
    add(MenuEntry.Item(if (filters.descending) L("Décroissant") else L("Croissant"), checked = filters.descending) { onFilters(filters.copy(descending = !filters.descending)) })
    if (filters.mode.supportsStatusFilter) {
        add(MenuEntry.Divider)
        add(MenuEntry.Header(L("Statut")))
        for (status in WineStatusFilter.entries) add(MenuEntry.Item(status.label, status.icon, checked = status == filters.status) { onFilters(filters.copy(status = status)) })
    }
    add(MenuEntry.Divider)
    add(MenuEntry.Header(L("Type")))
    add(MenuEntry.Item(L("Tous"), "circle.dashed", checked = filters.type == null) { onFilters(filters.copy(type = null)) })
    for (type in BeverageType.entries) add(MenuEntry.Item(type.label, type.icon, checked = type == filters.type) { onFilters(filters.copy(type = type)) })
    add(MenuEntry.Divider)
    add(MenuEntry.Header(L("Couleur")))
    add(MenuEntry.Item(L("Toutes"), "circle.dashed", checked = filters.color == null) { onFilters(filters.copy(color = null)) })
    for (color in WineColor.entries) add(MenuEntry.Item(color.label, "circle.fill", checked = color == filters.color) { onFilters(filters.copy(color = color)) })
}

@Preview
@Composable
private fun WineListPagePreview() = PreviewSurface {
    WineListPage(WineListFilters(), WineGroup.of(WinesShowcaseFixtures.list, WineListFilters()), {}, {}, {}, {})
}
