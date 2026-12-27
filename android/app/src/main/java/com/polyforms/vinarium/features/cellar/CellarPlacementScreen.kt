package com.polyforms.vinarium.features.cellar

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.polyforms.vinarium.features.cellar.components.pages.CellarPlacementPage
import com.polyforms.vinarium.features.cellar.components.pages.PlacedWine
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.platform.LoadingState
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.PullToRefreshSurface
import com.polyforms.vinarium.shared.platform.SheetBar
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

/** Puts a bottle in a cellar: at once where the place is already known, else where the reader says (`CellarPlacementView.swift`). */
class CellarPlacementModel(
    private val wineID: String,
    /** A slot already chosen: the bottle goes there without asking. The grid only shows when the slot was taken meanwhile. */
    val slot: SlotTarget? = null,
    /** The cellar the scan was opened from. Without slots, the bottle goes there without asking. */
    val cellar: CellarSummary? = null,
    /** Opens on the cellar the cave tab was left on: the one being filled. */
    initialCellarID: String? = CellarSelection.stored(),
    private val client: CellarClient = CellarClient.live,
) {
    var cellarID by mutableStateOf(cellar?.id ?: initialCellarID)
        private set
    var grid by mutableStateOf<MoveGrid?>(null)
        private set
    var suggestion by mutableStateOf<String?>(null)
        private set
    var loadFailed by mutableStateOf(false)
        private set
    var isPlacing by mutableStateOf(false)
        private set
    var error by mutableStateOf<String?>(null)
    private var wasRefused by mutableStateOf(false)

    /** Where the bottle goes is known: nothing to ask. */
    val goesStraight: Boolean get() = !wasRefused && (slot != null || cellar?.isOpen == true)
    val shown: CellarSummary? get() = grid?.cellars?.let { cellars -> cellars.firstOrNull { it.id == cellarID } ?: cellars.firstOrNull { it.isPrimary } }
    val rows: List<MoveGrid.Row> get() = grid?.takeIf { it.cellar.id == shown?.id }?.shownRows(freeOnly = true).orEmpty()

    fun select(id: String) {
        cellarID = id
    }

    suspend fun load() {
        loadFailed = false
        val asked = cellarID
        try {
            val fresh = client.grid(withSuggestion = true, asked)
            if (asked != cellarID) return
            grid = MoveGrid.of(fresh, asked)
            suggestion = fresh.suggestion
            loadFailed = grid == null
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            if (asked != cellarID) return
            // The remembered cellar is gone: the primary one takes over.
            if (failure is ApiError.Domain && failure.code == "NOT_FOUND" && asked != null) {
                cellarID = null
                return
            }
            reportError(failure)
            loadFailed = grid == null
        }
    }

    /** To the place known beforehand. Null when refused: the grid then asks. */
    suspend fun placeStraight(): BottlePlace? {
        val target = slot
        return try {
            if (target != null) {
                client.place(wineID, Destination.Slot(target.rowLabel, target.colLabel, target.cellarID))
                BottlePlace.Slot(target.position)
            } else {
                val open = cellar ?: return null
                client.place(wineID, Destination.Open(open.id))
                BottlePlace.Cellar(open.displayName)
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            reportError(failure)
            wasRefused = true
            null
        }
    }

    /** To the slot tapped, or into the cellar without slots shown. Null when refused, and the cellar is read again. */
    suspend fun place(slot: GridSlot?): BottlePlace? {
        val cellar = shown
        if (isPlacing || cellar == null || slot == null && !cellar.isOpen) return null
        isPlacing = true
        return try {
            client.place(wineID, slot?.let { Destination.Slot(it.rowLabel, it.colLabel, cellar.id) } ?: Destination.Open(cellar.id))
            if (slot != null) BottlePlace.Slot("${slot.rowLabel}${slot.colLabel}") else BottlePlace.Cellar(cellar.displayName)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            error = reportError(failure)
            load()
            null
        } finally {
            isPlacing = false
        }
    }
}

@Composable
fun CellarPlacementScreen(wine: PlacedWine, slot: SlotTarget? = null, cellar: CellarSummary? = null, onCancel: () -> Unit, onPlaced: (BottlePlace) -> Unit) {
    val model = remember { CellarPlacementModel(wine.id, slot, cellar) }
    val placed by rememberUpdatedState(onPlaced)
    LaunchedEffect(model.goesStraight, model.cellarID) {
        // The app's scope: a bottle on its way is placed even if the screen goes.
        if (model.goesStraight) accountScope.launch { model.placeStraight()?.let { placed(it) } } else model.load()
    }
    if (model.goesStraight) return LoadingState(label = if (slot != null) L("Rangement en %@…", slot.label) else L("Rangement dans %@…", cellar?.displayName.orEmpty()))
    if (model.grid == null) return Column(Modifier.fillMaxSize()) {
        // A way out: without it a failed grid leaves nothing to tap.
        SheetBar(L("Placement"), leading = { ToolbarIconButton(L("Annuler"), "xmark", onClick = onCancel) })
        if (model.loadFailed) PullToRefreshSurface({ model.load() }) { Spacer(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) }
        else LoadingState(label = L("Chargement de la cave..."))
    }
    CellarPlacementPage(wine, model.rows, model.grid?.cellars.orEmpty(), model.shown, model.suggestion, model.isPlacing, onCancel, model::select) { chosen ->
        accountScope.launch { model.place(chosen)?.let { placed(it) } }
    }
    model.error?.let { MessageAlert(L("Erreur"), it) { model.error = null } }
}
