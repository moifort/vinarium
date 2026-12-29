package com.polyforms.vinarium.features.dashboard.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveOpening
import com.polyforms.vinarium.features.dashboard.DashboardCellar
import com.polyforms.vinarium.features.dashboard.DashboardData
import com.polyforms.vinarium.features.dashboard.DashboardFixtures
import com.polyforms.vinarium.features.dashboard.DashboardWine
import com.polyforms.vinarium.features.dashboard.components.molecules.HomeAmbience
import com.polyforms.vinarium.features.dashboard.components.organisms.EmptyCellarWelcome
import com.polyforms.vinarium.features.dashboard.components.organisms.FeaturedWineCarousel
import com.polyforms.vinarium.features.dashboard.components.organisms.HomeCellarActivity
import com.polyforms.vinarium.features.dashboard.components.organisms.HomeCellarSection
import com.polyforms.vinarium.features.dashboard.components.organisms.HomeFigure
import com.polyforms.vinarium.features.dashboard.components.organisms.HomeFigures
import com.polyforms.vinarium.features.dashboard.components.organisms.HomeShelfKind
import com.polyforms.vinarium.features.dashboard.components.organisms.HomeWineShelf
import com.polyforms.vinarium.features.dashboard.home
import com.polyforms.vinarium.features.search.SearchToolbarButton
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.PullToRefreshSurface
import com.polyforms.vinarium.shared.platform.ScrollAwayBar
import com.polyforms.vinarium.shared.platform.ScrollAwayBarHeight
import com.polyforms.vinarium.shared.platform.ScrollBarState
import com.polyforms.vinarium.shared.platform.TabBarClearance

sealed interface HomeAction {
    data class Figure(val figure: HomeFigure) : HomeAction
    data class OpenWine(val id: String) : HomeAction

    /** Asks to add the wine to the favourites, or to take it off. */
    data class Favorite(val wine: DashboardWine) : HomeAction
    data object SeeTastings : HomeAction
    data object SeeMoves : HomeAction
    data object SeeFavorites : HomeAction
    data object OpenSettings : HomeAction
    data class Configure(val setup: DashboardCellar.Setup) : HomeAction

    /** The free slots' tile: the cave opens on the cellar the tiles describe. */
    data class Capacity(val opening: CaveOpening) : HomeAction

    /** The empty cellar's one button. */
    data object Scan : HomeAction
}

/** How far the page is scrolled as it opens: just under the status bar, its bar out of sight. */
private val opening = 50.dp

/** How far past that scrolling up calls the bar: above, it would land over the figures. */
private val figuresClearance = 70.dp

/** The home tab. Empty shelves and the moves are hidden on their own (`DashboardPage.swift`). */
@Composable
fun DashboardPage(home: DashboardData, onRefresh: (suspend () -> Unit)? = null, onAction: (HomeAction) -> Unit) = Box(Modifier.fillMaxSize().background(Vinarium.colors.background)) {
    val density = LocalDensity.current
    val scroll = rememberScrollState(with(density) { opening.roundToPx() })
    val bar = remember { ScrollBarState(isCalled = false) }
    LaunchedEffect(scroll, density) {
        var old = scroll.value
        snapshotFlow { scroll.value }.collect { new ->
            with(density) { bar.follow(old.toDp().value, new.toDp().value, (opening + figuresClearance).value) }
            old = new
        }
    }
    // A page too short to open under the bar keeps it in sight.
    val isShort by remember(density) { derivedStateOf { scroll.maxValue <= with(density) { opening.roundToPx() } } }
    val top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding() + ScrollAwayBarHeight
    PullToRefreshSurface(onRefresh) {
        Column(Modifier.fillMaxSize().verticalScroll(scroll).padding(bottom = TabBarClearance)) {
            if (home.isEmptyCellar) Box {
                HomeAmbience(Modifier.wrapContentSize(Alignment.TopCenter, unbounded = true).offset(y = top - 280.dp).size(LocalConfiguration.current.screenWidthDp.dp + 120.dp, 760.dp))
                EmptyCellarWelcome(Modifier.padding(top = top + 44.dp)) { onAction(HomeAction.Scan) }
            } else Filled(home, top, onAction)
        }
    }
    ScrollAwayBar(L("Accueil"), bar.isCalled || isShort) {
        ToolbarIconButton(L("Réglages"), "gearshape") { onAction(HomeAction.OpenSettings) }
        SearchToolbarButton()
    }
}

@Composable
private fun ColumnScope.Filled(home: DashboardData, top: Dp, onAction: (HomeAction) -> Unit) {
    val open = { id: String -> onAction(HomeAction.OpenWine(id)) }
    // The figures head the page over the first wine's sky.
    val figures = @Composable { HomeFigures(home.bottleCount, home.readyCount, home.favoriteCount, home.totalValue, Modifier.padding(top = top + 14.dp)) { onAction(HomeAction.Figure(it)) } }
    if (home.featured.isEmpty()) figures() else FeaturedWineCarousel(home.featured, onOpen = open, onFavorite = { onAction(HomeAction.Favorite(it)) }) {
        figures()
        Spacer(Modifier.height(8.dp))
    }
    if (home.cellars.isNotEmpty()) HomeCellarSection(home.cellars, onConfigure = { onAction(HomeAction.Configure(it)) }) { onAction(HomeAction.Capacity(it)) }
    if (home.tastings.isNotEmpty()) HomeWineShelf(
        L("Dégustations récentes"), home.tastings, HomeShelfKind.TASTINGS, Modifier.padding(top = if (home.cellars.isEmpty()) 12.dp else 18.dp), { onAction(HomeAction.SeeTastings) }, open,
    )
    if (home.recent.isNotEmpty()) HomeCellarActivity(home.recent, Modifier.padding(top = if (home.tastings.isEmpty()) 18.dp else 24.dp), { onAction(HomeAction.SeeMoves) }, open)
    if (home.favorites.isNotEmpty()) HomeWineShelf(L("Mes favoris"), home.favorites, HomeShelfKind.FAVORITES, Modifier.padding(top = 24.dp, bottom = 8.dp), { onAction(HomeAction.SeeFavorites) }, open)
}

@Preview
@Composable
private fun DashboardPagePreview() = PreviewSurface { DashboardPage(DashboardFixtures.home) {} }
