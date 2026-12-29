package com.polyforms.vinarium.features.cellar

import androidx.compose.ui.platform.LocalView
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
import com.polyforms.vinarium.features.cellar.components.pages.CaveAction
import com.polyforms.vinarium.features.cellar.components.pages.CaveContent
import com.polyforms.vinarium.features.cellar.components.pages.CaveLanding
import com.polyforms.vinarium.features.cellar.components.pages.CellarPage
import com.polyforms.vinarium.features.cellar.components.pages.moveSheetGround
import com.polyforms.vinarium.features.wines.LeaveCellarDialog
import com.polyforms.vinarium.features.wines.WineDetailCache
import com.polyforms.vinarium.features.wines.WineDetailModel
import com.polyforms.vinarium.features.wines.WineDetailScreen
import com.polyforms.vinarium.features.wines.WinePreview
import com.polyforms.vinarium.features.wines.components.organisms.ConsumptionSheet
import com.polyforms.vinarium.features.wines.components.organisms.GiftSheet
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.platform.LoadingState
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.PullToRefreshSurface
import com.polyforms.vinarium.shared.platform.ReloadOnChange
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.currentNavigator
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** The cave tab: every cellar, its bottles and its free slots (`CellarView.swift`). */
@Composable
fun CellarScreen(
    /** Changes when the cave must be read again: the tab is visited, a bottle was added elsewhere. */
    visit: Int,
    /** What the home asked the cave to open on, taken once. */
    opening: CaveOpening?,
    onOpened: () -> Unit,
    /** The cellar on screen, null across them all: what the add button scans for. */
    onCellarShown: (CellarSummary?) -> Unit,
    /** The empty cellar's button. */
    onScan: (CellarSummary) -> Unit,
    /** The bottle to scan for a free slot. */
    onScanFor: (SlotTarget) -> Unit,
    /** A free slot a scan just filled, shown again with its bottle. */
    filled: SlotTarget? = null,
    onFilledShown: () -> Unit = {},
) {
    val navigator = currentNavigator
    val scope = rememberCoroutineScope()
    val view = LocalView.current
    val model = remember { CellarGridModel(scope) }
    var isJournalShown by remember { mutableStateOf(false) }
    var filling by remember { mutableStateOf<SlotTarget?>(null) }
    var landed by remember { mutableStateOf<CaveLanding?>(null) }
    var leaving by remember { mutableStateOf<Wine?>(null) }
    var consumed by remember { mutableStateOf<Wine?>(null) }
    var given by remember { mutableStateOf<Wine?>(null) }

    /** Shows the cave again with the bottle where it was put, every slot around it. */
    suspend fun land(target: SlotTarget, message: String) {
        model.showFreeOnly(false)
        model.load()
        val landing = CaveLanding(target.cellarID, target.position, message)
        landed = landing
        @Suppress("DEPRECATION") view.announceForAccessibility(message)
        delay(2600)
        if (landed == landing) landed = null
    }

    // Before the visit's load, which reads the cellar chosen here.
    LaunchedEffect(opening) {
        if (opening == null) return@LaunchedEffect
        navigator.popToRoot()
        model.open(opening)
        onOpened()
    }
    LaunchedEffect(visit) { model.load() }
    ReloadOnChange { model.load() }
    val shown = model.shownCellar
    LaunchedEffect(shown) { onCellarShown(shown) }
    LaunchedEffect(filled) {
        if (filled == null) return@LaunchedEffect
        // Placed elsewhere when the slot was taken meanwhile: the reload shows it.
        scope.launch { land(filled, L("Bouteille rangée en cave")) }
        onFilledShown()
    }

    if (!model.hasContent && model.cellars.isEmpty()) {
        // Nothing from last time: a wait, or a pull that asks again.
        if (model.isLoading) LoadingState() else PullToRefreshSurface({ model.load() }) { Spacer(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) }
    } else CellarPage(
        CaveContent(
            model.cellars, model.selectedID, model.search, model.freeOnly, model.rails, isEmpty = model.cards.isEmpty(), isLoading = !model.hasContent && model.isLoading,
            loadFailed = !model.hasContent && model.loadFailed, movesForward = model.movesForward, hasMore = model.hasMore && !model.isLoading, loadMoreFailed = model.loadMoreFailed, landed = landed,
        ),
        onRefresh = { model.load() },
    ) { action ->
        when (action) {
            is CaveAction.Select -> model.select(action.cellarID)
            is CaveAction.Find -> model.find(action.search)
            is CaveAction.ShowFreeOnly -> model.showFreeOnly(action.freeOnly)
            is CaveAction.OpenWine -> {
                WineDetailCache.prefetch(action.bottleID)
                val preview = model.wine(action.bottleID)?.let(WinePreview::of)
                navigator.push(hidesTabBar = true) { WineDetailScreen(action.bottleID, preview) }
            }
            is CaveAction.TakeOut -> leaving = model.wine(action.bottleID)
            is CaveAction.Prefetch -> model.prefetch(action.key)
            CaveAction.LoadMore -> scope.launch { model.loadMore() }
            CaveAction.ShowJournal -> isJournalShown = true
            is CaveAction.OpenFreeSlot -> filling = action.target
            CaveAction.StartSearch -> scope.launch { model.startSearch() }
            is CaveAction.Scan -> onScan(action.cellar)
        }
    }

    Sheet(isJournalShown, { isJournalShown = false }, ground = moveSheetGround) { JournalScreen(shown, isOnlyCellar = model.cellars.size == 1) { isJournalShown = false } }
    Sheet(filling, { filling = null }, ground = moveSheetGround) { target ->
        BottleMoveScreen(
            BottleMoveModel.Purpose.Fill(target), model.cellars,
            onScan = {
                filling = null
                onScanFor(target)
            },
            onClose = { filling = null },
        ) { _, from ->
            filling = null
            scope.launch { land(target, L("Bouteille déplacée de %@ en %@", from, target.label)) }
        }
    }
    leaving?.let { wine -> LeaveCellarDialog(wine.name, { leaving = null }, onGift = { given = wine }) { consumed = wine } }
    Sheet(consumed, { consumed = null }) { wine ->
        LeavingSheet(wine) { bottle -> ConsumptionSheet(emptyList(), { consumed = null }) { tasting -> bottle.consume(tasting).also { if (it) consumed = null } } }
    }
    Sheet(given, { given = null }) { wine ->
        LeavingSheet(wine) { bottle -> GiftSheet({ given = null }) { gift -> bottle.give(gift).also { if (it) given = null } } }
    }
}

/** A sheet that takes a bottle out, and what went wrong with it. */
@Composable
private fun LeavingSheet(wine: Wine, content: @Composable (WineDetailModel) -> Unit) {
    val model = remember { WineDetailModel(wine.id, WinePreview.of(wine)) }
    content(model)
    model.sheet.message?.let { MessageAlert(L("Erreur"), it) { model.sheet.message = null } }
}
