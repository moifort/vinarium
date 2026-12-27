package com.polyforms.vinarium.features.search

import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import com.polyforms.vinarium.features.search.components.pages.SearchPage
import com.polyforms.vinarium.features.wines.WineDetailCache
import com.polyforms.vinarium.features.wines.WineDetailScreen
import com.polyforms.vinarium.features.wines.WinePreview
import com.polyforms.vinarium.shared.platform.NavigationStack
import com.polyforms.vinarium.shared.platform.Navigator
import com.polyforms.vinarium.shared.platform.ReloadOnChange

/** The global search over the whole app; closing it goes back to the page it was called from (`SearchView.swift`). */
@Composable
fun SearchScreen(onClose: () -> Unit) {
    val navigator = remember { Navigator() }
    NavigationStack(navigator) {
        val scope = rememberCoroutineScope()
        val model = remember { SearchViewModel(scope) }
        ReloadOnChange { if (model.hasActiveSearch) model.search() }
        SearchPage(
            model.query, model.filters, model.results, model.hasActiveSearch, model.isLoading, model.hasFailed, model::type, model::turn, onClose, startsTyping = navigator.depth == 0 && model.query.isEmpty(),
        ) { wine ->
            WineDetailCache.prefetch(wine.id)
            navigator.push { WineDetailScreen(wine.id, WinePreview.of(wine)) }
        }
    }
}
