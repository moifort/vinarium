package com.polyforms.vinarium.features.wines

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import com.polyforms.vinarium.features.wines.components.pages.WineListPage
import com.polyforms.vinarium.features.wines.components.pages.WinesPage
import com.polyforms.vinarium.shared.platform.ReloadOnChange
import com.polyforms.vinarium.shared.platform.currentNavigator

/** The last tab: a first page of tiles and shelves, and the full list behind it. */
@Composable
fun WinesScreen(
    /** A list to open at once, asked by the home or by a scan. */
    opening: WineListOpening?,
    onOpened: () -> Unit,
) {
    val navigator = currentNavigator
    val scope = rememberCoroutineScope()
    val model = remember { WinesViewModel() }
    LaunchedEffect(Unit) { model.load() }
    ReloadOnChange { model.reload() }
    // A home shortcut may be the first time this tab is composed.
    LaunchedEffect(opening) {
        if (opening == null) return@LaunchedEffect
        onOpened()
        navigator.push { WineListScreen(opening) }
    }
    WinesPage(
        model.showcase, model.portraits, model.loadFailed, onRefresh = { model.load() },
        onOpenList = { navigator.push { WineListScreen(WineListOpening.ALL) } },
        onOpenWine = { bottle -> 
            WineDetailCache.prefetch(bottle.id)
            navigator.push(hidesTabBar = true) { WineDetailScreen(bottle.id, WinePreview.of(bottle)) }
         },
    )
}

/** The full list, pushed from the wines tab's first page. */
@Composable
fun WineListScreen(opening: WineListOpening) {
    val navigator = currentNavigator
    val scope = rememberCoroutineScope()
    val model = remember { WineListViewModel(opening, scope) }
    LaunchedEffect(Unit) { model.load() }
    ReloadOnChange { model.reloadInPlace() }
    WineListPage(
        model.filters, model.groups, model::turn, onWine = { wine ->
            WineDetailCache.prefetch(wine.id)
            navigator.push(hidesTabBar = true) { WineDetailScreen(wine.id, WinePreview.of(wine)) }
        }, onBack = navigator::pop,
        onRefresh = { model.refresh() }, model.hasMore, model.isLoading, model.loadMoreFailed, model.loadFailed, model::prefetch, onLoadMore = { model.loadMore() },
    )
}
