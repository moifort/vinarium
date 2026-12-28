package com.polyforms.vinarium.features.scan.bottles

import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.vector.group
import androidx.compose.ui.semantics.selected
import com.polyforms.vinarium.features.cellar.CellarSelection
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottlePlacementPage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleScanDonePage
import com.polyforms.vinarium.features.scan.bottles.components.pages.PlacementAction
import com.polyforms.vinarium.features.scan.bottles.components.pages.PlacementContent
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.platform.ChoiceAlert
import com.polyforms.vinarium.shared.platform.LoadingState
import kotlinx.coroutines.launch

/** The bottles of the batch, one after another, each on the cellar's free slots (`BottlePlacementScreen.swift`). */
@Composable
fun BottlePlacementScreen(model: BottlePlacementViewModel) {
    val scope = rememberCoroutineScope()
    var isFinishing by remember { mutableStateOf(false) }
    LaunchedEffect(model) { model.load() }
    BackHandler { isFinishing = true }
    // The app's scope: a bottle on its way is placed even if the screen goes.
    fun place() {
        accountScope.launch { model.place() }
    }
    model.content?.let { content ->
        BottlePlacementPage(content) { action ->
            when (action) {
                is PlacementAction.Select -> model.select(action.slot)
                is PlacementAction.Show -> scope.launch { model.show(action.cellarID) }
                PlacementAction.Unpack -> model.unpack()
                PlacementAction.Repack -> model.repack()
                PlacementAction.Place -> place()
                PlacementAction.Later -> model.skip()
                PlacementAction.Back -> scope.launch { model.back() }
                PlacementAction.Retry -> scope.launch { model.load() }
                PlacementAction.Finish -> isFinishing = true
            }
        }
    }
    if (isFinishing) ChoiceAlert(
        L("Terminer le rangement ?"), L("Les autres bouteilles pourront être rangées plus tard."), L("Terminer"), model::finish, L("Continuer le rangement"),
    ) { isFinishing = false }
    if (model.placeFailed) ChoiceAlert(
        L("Rangement impossible"), if (model.isWhole) L("Des bouteilles de la caisse restent à ranger.") else L("La bouteille n'a pas changé de place."), L("Réessayer"), ::place,
    ) { model.placeFailed = false }
}

/** What the page draws; null once no bottle is left. */
internal val BottlePlacementViewModel.content: PlacementContent?
    get() {
        val plan = plan
        return PlacementContent(
            bottle = current ?: return null, number = index + 1, total = bottles.size,
            cellar = when {
                plan == null -> if (loadFailed) PlacementContent.Cellar.Failed else PlacementContent.Cellar.Loading
                plan.isOpen -> PlacementContent.Cellar.Open(shownCellar?.displayName.orEmpty())
                else -> PlacementContent.Cellar.Slots(plan.slots, free, selected)
            },
            count = group.count(),
            packing = when {
                isWhole -> PlacementContent.Packing.Whole(canUnpack)
                canRepack -> PlacementContent.Packing.Unpacked
                else -> PlacementContent.Packing.Loose
            },
            cellars = plan?.cellars.orEmpty(), shownCellar = shownCellar, isPlaced = currentPlacement != null, canGoBack = canGoBack, isPlacing = isPlacing,
        )
    }

/** The bottles of one wine case, placed one after another, then where each went (`CasePlacementScreen.swift`). */
@Composable
fun CasePlacementScreen(
    bottles: List<BottleToPlace>,
    /** The cellar the scan was opened from: without slots, the case goes there unasked. */
    cellar: CellarSummary?,
    cellarID: String? = null,
    /** Whether a bottle went to a cellar. */
    onFinished: (isPlaced: Boolean) -> Unit,
) {
    val model = remember {
        // Null is the primary cellar, so a cellar given never falls back on the remembered one.
        BottlePlacementViewModel(bottles, cellarID ?: if (cellar != null) cellar.placementID else CellarSelection.stored())
    }
    var isGoingStraight by remember { mutableStateOf(cellar?.isOpen == true) }
    when {
        model.isFinished -> {
            val finish = { onFinished(model.placements.isNotEmpty()) }
            BackHandler(onBack = finish)
            BottleScanDonePage(model.placed, finish)
        }
        cellar != null && isGoingStraight -> {
            BackHandler {}
            LoadingState(label = L("Rangement dans %@…", cellar.displayName))
            LaunchedEffect(Unit) {
                accountScope.launch {
                    model.placeAll(cellar)
                    // A bottle refused is left on screen, to place by hand.
                    isGoingStraight = false
                }
            }
        }
        else -> BottlePlacementScreen(model)
    }
}
