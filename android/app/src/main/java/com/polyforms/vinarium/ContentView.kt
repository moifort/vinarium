package com.polyforms.vinarium

import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.mutableStateSetOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.zIndex
import com.polyforms.vinarium.features.cellar.CaveOpening
import com.polyforms.vinarium.features.cellar.CellarScreen
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.SlotTarget
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.dashboard.DashboardScreen
import com.polyforms.vinarium.features.scan.ScanCellar
import com.polyforms.vinarium.features.scan.ScanOutcome
import com.polyforms.vinarium.features.scan.ScanScreen
import com.polyforms.vinarium.features.scan.ScanStart
import com.polyforms.vinarium.features.scan.bottles.BottleScanScreen
import com.polyforms.vinarium.features.scan.components.organisms.AddWineSheet
import com.polyforms.vinarium.features.scan.components.organisms.AddWineSource
import com.polyforms.vinarium.features.search.LocalSearch
import com.polyforms.vinarium.features.search.SearchScreen
import com.polyforms.vinarium.features.settings.SettingsHomeScreen
import com.polyforms.vinarium.features.subscription.LocalSubscriptions
import com.polyforms.vinarium.features.wines.WineListOpening
import com.polyforms.vinarium.features.wines.WinesScreen
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.platform.FloatingTabBar
import com.polyforms.vinarium.shared.platform.FullScreenCover
import com.polyforms.vinarium.shared.platform.NavigationStack
import com.polyforms.vinarium.shared.platform.Navigator
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.TabItem
import com.polyforms.vinarium.shared.platform.jpeg
import com.polyforms.vinarium.shared.platform.pickedPhoto
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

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
    var isSearching by rememberSaveable { mutableStateOf(false) }
    CompositionLocalProvider(LocalSearch provides { isSearching = true }) { Tabs(isSearching) }
    FullScreenCover(if (isSearching) Unit else null, { isSearching = false }) { SearchScreen { isSearching = false } }
}

@Composable
private fun Tabs(isSearching: Boolean) {
    var selected by rememberSaveable { mutableStateOf(TabSelection.HOME) }
    val content = listOf(TabSelection.HOME, TabSelection.CELLAR, TabSelection.WINES)
    val navigators = remember { content.associateWith { Navigator() } }
    val opened = remember { mutableStateSetOf(selected) }
    var areSettingsShown by rememberSaveable { mutableStateOf(false) }
    var cellarShown by remember { mutableStateOf<CellarSummary?>(null) }
    var caveVisit by remember { mutableIntStateOf(0) }
    var listOpening by remember { mutableStateOf<WineListOpening?>(null) }
    var caveOpening by remember { mutableStateOf<CaveOpening?>(null) }
    var filled by remember { mutableStateOf<SlotTarget?>(null) }
    var adding by remember { mutableStateOf<Adding?>(null) }
    var scan by remember { mutableStateOf<ScanOpening?>(null) }
    var bottleScan by remember { mutableStateOf<BottleScanOpening?>(null) }
    val select = { tab: TabSelection ->
        if (tab == TabSelection.CELLAR) caveVisit += 1
        opened += tab
        selected = tab
    }
    val subscriptions = LocalSubscriptions.current
    // Looking at a cellar without a plan: adding a bottle is the wall's offer.
    fun offerOr(add: () -> Unit) = if (subscriptions?.isBrowsing == true) subscriptions.stopBrowsing() else add()
    val add = { cellar: ScanCellar? -> offerOr { adding = Adding(cellar) } }
    Box(Modifier.fillMaxSize()) {
        // A tab opened once stays composed under the others, found again as it was left.
        for (tab in content.filter { it in opened }) key(tab) {
            val isSelected = tab == selected
            Box(Modifier.zIndex(if (isSelected) 1f else 0f).graphicsLayer { alpha = if (isSelected) 1f else 0f }) {
                NavigationStack(navigators.getValue(tab), active = isSelected && !areSettingsShown && !isSearching) {
                    when (tab) {
                        TabSelection.WINES -> WinesScreen(listOpening) { listOpening = null }
                        TabSelection.CELLAR -> CellarScreen(caveVisit, caveOpening, { caveOpening = null }, { cellarShown = it }, onScan = { add(ScanCellar(it, isMeantForIt = true)) }, onScanFor = { offerOr { scan = ScanOpening(slot = it) } }, filled) { filled = null }
                        else -> DashboardScreen(
                            onOpenCave = {
                                caveOpening = it
                                select(TabSelection.CELLAR)
                            },
                            onOpenWines = {
                                listOpening = it
                                select(TabSelection.WINES)
                            },
                            onScan = { add(null) }, onOpenSettings = { areSettingsShown = true },
                        )
                    }
                }
            }
        }
        if (!navigators.getValue(selected).hidesTabBar) FloatingTabBar(
            tabs = content.map { TabItem(it, it.label, it.symbol) },
            selected = selected,
            onSelect = { if (it == selected) navigators.getValue(it).popToRoot() else select(it) },
            trailing = TabItem(TabSelection.SCAN, TabSelection.SCAN.label, TabSelection.SCAN.symbol),
            // From the cave, the bottle goes in the cellar on screen.
            onTrailing = { add(if (selected == TabSelection.CELLAR) cellarShown?.let { ScanCellar(it) } else null) },
            modifier = Modifier.align(Alignment.BottomCenter).zIndex(2f),
        )
    }
    Sheet(areSettingsShown, { areSettingsShown = false }) { SettingsHomeScreen { areSettingsShown = false } }
    AddingSheet(adding, { adding = null }, onScan = { scan = it }) { bottleScan = it }
    FullScreenCover(scan, { scan = null }) { opening ->
        ScanScreen(opening.start, opening.description, opening.slot, opening.cellar, onClose = { scan = null }) { outcome ->
            scan = null
            when {
                opening.slot != null -> if (outcome == ScanOutcome.ADDED_TO_CELLAR) filled = opening.slot
                outcome == ScanOutcome.ADDED_TO_CELLAR -> select(TabSelection.CELLAR)
                else -> {
                    listOpening = when (outcome) {
                        ScanOutcome.ADDED_TO_FAVORITES -> WineListOpening.FAVORITES
                        ScanOutcome.ADDED_TO_RECOMMENDATIONS -> WineListOpening.RECOMMENDED
                        // The list, where the new wine comes first.
                        else -> WineListOpening.ALL
                    }
                    select(TabSelection.WINES)
                }
            }
        }
    }
    FullScreenCover(bottleScan, { bottleScan = null }) { opening ->
        BottleScanScreen(opening.cellar) { added ->
            bottleScan = null
            if (added) select(TabSelection.CELLAR)
        }
    }
}

/** The add sheet, and the cellar it was opened from. */
private data class Adding(val cellar: ScanCellar?)

/** What a scanner opens on. */
private data class ScanOpening(val start: ScanStart = ScanStart.Camera, val description: String? = null, val slot: SlotTarget? = null, val cellar: ScanCellar? = null)

private data class BottleScanOpening(val cellar: CellarSummary?)

/** The long side a photo already taken leaves at. */
private const val PICKED_SIDE = 1000

/** The sheet behind the add button, then what it chose. */
@Composable
private fun AddingSheet(adding: Adding?, onClose: () -> Unit, onScan: (ScanOpening) -> Unit, onBottles: (BottleScanOpening) -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val hasCamera = remember { context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY) }
    // Typed on the sheet: sent alone, or carried by the photo chosen there.
    var description by rememberSaveable { mutableStateOf("") }
    val typed = description.trim().ifEmpty { null }
    var pickingFor by remember { mutableStateOf<ScanCellar?>(null) }
    val library = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val jpeg = withContext(Dispatchers.IO) { pickedPhoto(context, uri, PICKED_SIDE)?.jpeg() } ?: return@launch
            onScan(ScanOpening(ScanStart.Photo(jpeg), typed, cellar = pickingFor))
        }
    }
    LaunchedEffect(adding) { if (adding != null) description = "" }
    Sheet(adding, onClose) { opened ->
        AddWineSheet(description, hasCamera, { description = it }, onClose) { source ->
            onClose()
            when (source) {
                AddWineSource.Camera -> onScan(ScanOpening(description = typed, cellar = opened.cellar))
                AddWineSource.Several -> onBottles(BottleScanOpening(opened.cellar?.cellar))
                AddWineSource.Library -> {
                    pickingFor = opened.cellar
                    library.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                }
                is AddWineSource.Words -> onScan(ScanOpening(ScanStart.Text(source.text), cellar = opened.cellar))
            }
        }
    }
}
