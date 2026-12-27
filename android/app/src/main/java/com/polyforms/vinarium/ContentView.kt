package com.polyforms.vinarium

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.mutableStateSetOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.zIndex
import com.polyforms.vinarium.features.cellar.CellarScreen
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.settings.SettingsHomeScreen
import com.polyforms.vinarium.features.wines.WineListOpening
import com.polyforms.vinarium.features.wines.WinesScreen
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.molecules.NotPortedYet
import com.polyforms.vinarium.shared.platform.FloatingTabBar
import com.polyforms.vinarium.shared.platform.NavigationStack
import com.polyforms.vinarium.shared.platform.Navigator
import com.polyforms.vinarium.shared.platform.ScreenBar
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.TabItem

enum class TabSelection(val symbol: String) {
    HOME("tab.home.fill"), CELLAR("tab.cellar.fill"), WINES("tab.drinks.fill"), SCAN("tab.add.fill");

    val label: String
        get() = when (this) {
            HOME -> L("Accueil")
            CELLAR -> L("Cave")
            WINES -> L("Alcools")
            SCAN -> L("Ajouter")
        }
}

/**
 * The app once signed in: three tabs, each its own navigation stack, and the add button detached
 * at the bar's end, which opens a sheet rather than a tab.
 */
@Composable
fun ContentView() {
    var selected by rememberSaveable { mutableStateOf(TabSelection.HOME) }
    val content = listOf(TabSelection.HOME, TabSelection.CELLAR, TabSelection.WINES)
    val navigators = remember { content.associateWith { Navigator() } }
    val opened = remember { mutableStateSetOf(selected) }
    var areSettingsShown by rememberSaveable { mutableStateOf(false) }
    var cellarShown by remember { mutableStateOf<CellarSummary?>(null) }
    var caveVisit by remember { mutableIntStateOf(0) }
    var listOpening by remember { mutableStateOf<WineListOpening?>(null) }
    val isAdding = { navigators.getValue(selected).push { NotPortedYet(TabSelection.SCAN.label) } }
    Box(Modifier.fillMaxSize()) {
        // A tab opened once stays composed under the others, found again as it was left.
        for (tab in content.filter { it in opened }) key(tab) {
            val isSelected = tab == selected
            Box(Modifier.zIndex(if (isSelected) 1f else 0f).graphicsLayer { alpha = if (isSelected) 1f else 0f }) {
                NavigationStack(navigators.getValue(tab), active = isSelected && !areSettingsShown) {
                    // Each tab's screen replaces this one as it is ported (docs/android-guide.md#parity).
                    when (tab) {
                        TabSelection.WINES -> return@NavigationStack WinesScreen(listOpening) { listOpening = null }
                        TabSelection.CELLAR -> return@NavigationStack CellarScreen(caveVisit, { cellarShown = it }, onScan = { isAdding() }, onScanFor = { isAdding() })
                        else -> Unit
                    }
                    Column {
                        ScreenBar(tab.label, trailing = {
                            if (tab == TabSelection.HOME) ToolbarIconButton(L("Réglages"), "gearshape") { areSettingsShown = true }
                        })
                        NotPortedYet(tab.label)
                    }
                }
            }
        }
        if (!navigators.getValue(selected).hidesTabBar) FloatingTabBar(
            tabs = content.map { TabItem(it, it.label, it.symbol) },
            selected = selected,
            onSelect = { if (it == selected) navigators.getValue(it).popToRoot() else {
                    if (it == TabSelection.CELLAR) caveVisit += 1
                    opened += it
                    selected = it
                } },
            trailing = TabItem(TabSelection.SCAN, TabSelection.SCAN.label, TabSelection.SCAN.symbol),
            onTrailing = { navigators.getValue(selected).push { NotPortedYet(TabSelection.SCAN.label) } },
            modifier = Modifier.align(Alignment.BottomCenter).zIndex(2f),
        )
    }
    Sheet(areSettingsShown, { areSettingsShown = false }) { SettingsHomeScreen { areSettingsShown = false } }
}
