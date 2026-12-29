package com.polyforms.vinarium.features.dashboard

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.polyforms.vinarium.features.cellar.CaveOpening
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.JournalScreen
import com.polyforms.vinarium.features.cellar.components.pages.moveSheetGround
import com.polyforms.vinarium.features.dashboard.components.organisms.FavoriteConfirmationSheet
import com.polyforms.vinarium.features.dashboard.components.organisms.HomeFigure
import com.polyforms.vinarium.features.dashboard.components.pages.DashboardPage
import com.polyforms.vinarium.features.dashboard.components.pages.HomeAction
import com.polyforms.vinarium.features.settings.CellarReconfigureScreen
import com.polyforms.vinarium.features.wines.TastingEntry
import com.polyforms.vinarium.features.wines.WineClient
import com.polyforms.vinarium.features.wines.WineDetailCache
import com.polyforms.vinarium.features.wines.WineDetailScreen
import com.polyforms.vinarium.features.wines.WineListOpening
import com.polyforms.vinarium.shared.ActionRunner
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.platform.LoadingState
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.PullToRefreshSurface
import com.polyforms.vinarium.shared.platform.ReloadOnChange
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.currentNavigator
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** The home tab (`DashboardView.swift`). It asks the server once, then only when something changed. */
@Composable
fun DashboardScreen(onOpenCave: (CaveOpening) -> Unit, onOpenWines: (WineListOpening) -> Unit, onScan: () -> Unit, onOpenSettings: () -> Unit) {
    val navigator = currentNavigator
    val scope = rememberCoroutineScope()
    val model = remember { DashboardModel() }
    var isJournalShown by remember { mutableStateOf(false) }
    var setup by remember { mutableStateOf<DashboardCellar.Setup?>(null) }
    var candidate by remember { mutableStateOf<DashboardWine?>(null) }
    val favorite = remember { ActionRunner() }
    LaunchedEffect(Unit) { model.load() }
    ReloadOnChange { model.load() }

    val home = model.data
    if (home != null) DashboardPage(home, { model.load() }) { action ->
        when (action) {
            is HomeAction.Figure -> when (action.figure) {
                // They count the whole household: every cellar, its bottles shown.
                HomeFigure.BOTTLES, HomeFigure.READY, HomeFigure.VALUE -> onOpenCave(CaveOpening())
                HomeFigure.FAVORITES -> onOpenWines(WineListOpening.FAVORITES)
            }
            is HomeAction.OpenWine -> {
                WineDetailCache.prefetch(action.id)
                val preview = model.preview(action.id)
                navigator.push(hidesTabBar = true) { WineDetailScreen(action.id, preview) }
            }
            is HomeAction.Favorite -> candidate = action.wine
            HomeAction.SeeTastings -> onOpenWines(WineListOpening.TASTED)
            HomeAction.SeeMoves -> isJournalShown = true
            HomeAction.SeeFavorites -> onOpenWines(WineListOpening.FAVORITES)
            HomeAction.OpenSettings -> onOpenSettings()
            is HomeAction.Configure -> setup = action.setup
            is HomeAction.Capacity -> onOpenCave(action.opening)
            HomeAction.Scan -> onScan()
        }
    } else if (model.loadFailed) PullToRefreshSurface({ model.load() }) { Spacer(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) }
    else LoadingState()

    Sheet(candidate, { candidate = null }) { wine ->
        FavoriteConfirmationSheet(wine, favorite.isRunning, { candidate = null }) {
            // The server merges the flag into the wine's note: a tasting already there keeps its day, company and stars.
            accountScope.launch {
                favorite.run {
                    WineDetailCache.update(WineClient.live.save(wine.id, tasting = TastingEntry(isFavorite = !wine.isFavorite)))
                    model.markFavorite(wine.id, !wine.isFavorite)
                    candidate = null
                }
            }
        }
        favorite.message?.let { MessageAlert(L("Erreur"), it) { favorite.message = null } }
    }
    Sheet(isJournalShown, { isJournalShown = false }, ground = moveSheetGround) {
        // The only cellar of a household names its journal, as it does in the cave.
        val cellars = remember { WineDetailCache.latestCellars }
        JournalScreen(cellars.singleOrNull(), isOnlyCellar = cellars.size == 1) { isJournalShown = false }
    }
    // What it saves is announced like any change: the home reads itself again.
    Sheet(setup, { setup = null }) { shown ->
        CellarReconfigureScreen(CellarSummary(shown.id, null, isPrimary = true, rows = shown.rows, cols = shown.cols, zones = shown.zones), { setup = null }) {}
    }
}
