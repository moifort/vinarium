package com.polyforms.vinarium.features.search.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.search.SearchFilters
import com.polyforms.vinarium.features.search.SearchHit
import com.polyforms.vinarium.features.search.SearchResults
import com.polyforms.vinarium.features.search.components.molecules.SearchField
import com.polyforms.vinarium.features.search.components.molecules.SearchFilterChips
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.features.wines.components.organisms.wineGroups
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.atoms.WorkingRing
import com.polyforms.vinarium.shared.components.molecules.EmptyState
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.platform.LoadingState
import com.polyforms.vinarium.shared.platform.ScreenBar

/** The filters, the hits by kind, and the field above the keyboard (`SearchPage.swift`). */
@Composable
fun SearchPage(
    query: String, filters: SearchFilters, results: SearchResults, hasActiveSearch: Boolean, isLoading: Boolean, hasFailed: Boolean, onQuery: (String) -> Unit, onFilters: (SearchFilters) -> Unit,
    onClose: () -> Unit, startsTyping: Boolean = false, onWine: (Wine) -> Unit,
) = Column(Modifier.fillMaxSize().background(Vinarium.colors.background).navigationBarsPadding().imePadding()) {
    val colors = Vinarium.colors
    ScreenBar(L("Recherche"), leading = { ToolbarIconButton(L("Fermer"), "xmark", onClick = onClose) }) {
        if (isLoading) Box(Modifier.size(44.dp), Alignment.Center) { WorkingRing(color = colors.secondaryLabel) }
    }
    SearchFilterChips(filters, Modifier.padding(vertical = 8.dp), onFilters)
    VinariumDivider()
    // The server caps the hits it returns: said, rather than let the list pass for all that matched.
    if (results.hits.isNotEmpty() && results.total > results.hits.size) {
        Text(
            L("Les %lld premiers résultats sur %lld", results.hits.size, results.total), Modifier.padding(horizontal = 16.dp, vertical = 6.dp), style = Vinarium.type.footnote,
            color = colors.secondaryLabel,
        )
        VinariumDivider()
    }
    Box(Modifier.weight(1f)) {
        val groups = remember(results) { results.groups }
        when {
            !hasActiveSearch -> EmptyState("magnifyingglass", L("Rechercher"), L("Un nom de vin, un producteur, un millésime ou une personne — ou affinez avec les filtres ci-dessus."))
            groups.isNotEmpty() -> LazyColumn(Modifier.fillMaxSize().background(colors.groupedBackground), contentPadding = PaddingValues(bottom = 24.dp)) { wineGroups(groups, onWine = onWine) }
            isLoading -> LoadingState(label = L("Recherche…"))
            // The next keystroke or filter searches again.
            hasFailed -> Unit
            else -> EmptyState("magnifyingglass", L("Aucun résultat"), L("Aucun vin ne correspond à cette recherche."))
        }
    }
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { if (startsTyping) focus.requestFocus() }
    SearchField(query, L("Vin, producteur, personne…"), Modifier.padding(horizontal = 16.dp, vertical = 8.dp), focus, onQuery)
}

@Preview
@Composable
private fun SearchPagePreview() = PreviewSurface {
    val hits = WinesShowcaseFixtures.list.map { SearchHit(it, emptyList()) }
    SearchPage("margaux", SearchFilters(), SearchResults(hits, 80), true, false, false, {}, {}, {}) {}
}
