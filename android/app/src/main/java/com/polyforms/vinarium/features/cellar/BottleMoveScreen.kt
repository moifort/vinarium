package com.polyforms.vinarium.features.cellar

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import com.polyforms.vinarium.features.cellar.components.pages.BottleMovePage
import com.polyforms.vinarium.features.cellar.components.pages.MoveAction
import com.polyforms.vinarium.features.cellar.components.pages.MoveContent
import com.polyforms.vinarium.features.wines.WineDetailCache
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.platform.MessageAlert
import kotlinx.coroutines.launch

/** Moves a bottle to another slot or cellar, or fills a free slot with a bottle already in one of the household's cellars, on one page. */
@Composable
fun BottleMoveScreen(purpose: BottleMoveModel.Purpose, cellars: List<CellarSummary> = emptyList(), onScan: () -> Unit = {}, onClose: () -> Unit, /** Once written, even after the sheet is closed. */ onWritten: () -> Unit = {}, /** The sheet still being there. */ onMoved: (BottleMove, from: String) -> Unit) {
    val written by rememberUpdatedState(onWritten)
    val model = remember {
        BottleMoveModel(purpose, cellars, onWritten = { move ->
            WineDetailCache.remove(move.bottle.id)
            move.traded?.let { WineDetailCache.remove(it.id) }
            written()
        })
    }
    val scope = rememberCoroutineScope()
    val moved by rememberUpdatedState(onMoved)
    LaunchedEffect(model.cellarID) { model.load() }
    LaunchedEffect(model.phase) {
        val move = (model.phase as? BottleMoveModel.Phase.Finished)?.move ?: return@LaunchedEffect
        moved(move, model.text(move.from))
    }
    // Leaving the sheet or the app: what is shown as done is written.
    LifecycleEventEffect(Lifecycle.Event.ON_STOP) { model.writeNow() }
    DisposableEffect(Unit) { onDispose { model.writeNow() } }
    BottleMovePage(MoveContent.of(model)) { action ->
        when (action) {
            is MoveAction.Show -> model.show(action.cellarID)
            is MoveAction.Tap -> model.tap(action.slot)
            is MoveAction.Take -> model.take(action.bottle)
            MoveAction.Store -> model.store()
            MoveAction.Undo -> model.undo()
            MoveAction.Exchange -> model.exchange()
            MoveAction.DismissTaken -> model.dismissTaken()
            is MoveAction.ShowFreeOnly -> model.freeOnly = action.freeOnly
            is MoveAction.Search -> model.search(action.isSearching)
            is MoveAction.Find -> model.search = action.text
            MoveAction.Scan -> onScan()
            MoveAction.Retry -> scope.launch { model.load() }
            MoveAction.Close -> onClose()
        }
    }
    model.error?.let { MessageAlert(L("Erreur"), it) { model.error = null } }
}
