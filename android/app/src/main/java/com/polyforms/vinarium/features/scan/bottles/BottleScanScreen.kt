package com.polyforms.vinarium.features.scan.bottles

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.scan.CameraBar
import com.polyforms.vinarium.features.scan.CameraGuidance
import com.polyforms.vinarium.features.scan.CameraState
import com.polyforms.vinarium.features.scan.CameraView
import com.polyforms.vinarium.features.scan.bottles.BottleScanViewModel.Step
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleChecklistPage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleCorrectionPage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleScanDonePage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleScanFailurePage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleScanWaitPage
import com.polyforms.vinarium.features.scan.bottles.components.pages.ChecklistAction
import com.polyforms.vinarium.features.scan.components.organisms.CameraGuidancePill
import com.polyforms.vinarium.features.scan.components.organisms.Shutter
import com.polyforms.vinarium.features.subscription.PremiumScreen
import com.polyforms.vinarium.features.subscription.PremiumTrigger
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.platform.ChoiceAlert
import com.polyforms.vinarium.shared.platform.FullScreenCover
import com.polyforms.vinarium.shared.platform.LightStatusBar
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.PageExit
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.jpeg
import kotlinx.coroutines.launch

/** A photo of several bottles, from the shutter to the last bottle placed (`BottleScanScreen.swift`). */
@Composable
fun BottleScanScreen(
    /** The one the scanner was opened from: the bottles go there first. */
    cellar: CellarSummary?,
    /** Whether bottles were written. */
    onFinished: (added: Boolean) -> Unit,
) {
    val scope = rememberCoroutineScope()
    val model = remember { BottleScanViewModel(cellar) }
    val camera = remember { CameraState() }
    var correcting by remember { mutableStateOf<DetectedWine?>(null) }
    val step = model.step
    // Outlives the page: bottles being written are written even if the scanner goes.
    fun add() {
        accountScope.launch { model.addKept() }
    }
    fun leave() = when (step) {
        Step.DETECTING -> model.retake()
        Step.ADDING -> Unit
        else -> onFinished(step == Step.DONE)
    }
    BackHandler(step != Step.PLACING, ::leave)
    if (step == Step.CAMERA) LightStatusBar()
    Box(Modifier.fillMaxSize().background(Color.Black)) {
        AnimatedContent(
            // The checklist waits under the bottles being added, as the reader left it.
            if (step == Step.ADDING) Step.CHECKLIST else step, transitionSpec = { fadeIn(tween(300)) togetherWith fadeOut(tween(300)) }, label = "bottles",
        ) { shown ->
            when (shown) {
                Step.CAMERA -> Camera(camera, { onFinished(false) }) { jpeg -> scope.launch { model.detect(jpeg) } }
                Step.DETECTING -> BottleScanWaitPage(L("Lecture des étiquettes"), emptyList(), model::retake)
                Step.UNREAD, Step.NO_RESULT -> BottleScanFailurePage(shown == Step.UNREAD, onRetry = { scope.launch { model.retry() } }, onRetake = model::retake) { onFinished(false) }
                Step.CHECKLIST, Step.ADDING -> BottleChecklistPage(model.wines, model.kept, BottleScanViewModel.MAX_BOTTLES) { action ->
                    when (action) {
                        is ChecklistAction.Count -> model.setCount(action.count, action.id)
                        is ChecklistAction.Toggle -> model.toggle(action.id)
                        is ChecklistAction.Correct -> correcting = model.wines.firstOrNull { it.id == action.id }
                        ChecklistAction.Add -> add()
                        ChecklistAction.Retake -> model.retake()
                        ChecklistAction.Close -> onFinished(false)
                    }
                }
                Step.PLACING -> model.placement?.let { BottlePlacementScreen(it) }
                Step.DONE -> BottleScanDonePage(model.placement?.placed.orEmpty()) { onFinished(true) }
            }
        }
        AnimatedVisibility(step == Step.ADDING, enter = fadeIn(tween(300)), exit = fadeOut(tween(300))) {
            BottleScanWaitPage(L("Ajout en cours"), model.keptWines.map { it.look })
        }
    }
    FullScreenCover(correcting, { correcting = null }) { wine ->
        BottleCorrectionPage(wine, wine.id in model.kept, onCancel = { correcting = null }, onToggle = {
            model.toggle(wine.id)
            correcting = null
        }) {
            model.correct(wine.id, it)
            correcting = null
        }
    }
    if (model.addFailed) ChoiceAlert(L("Ajout impossible"), L("Les corrections sont conservées."), L("Réessayer"), ::add) { model.addFailed = false }
    Sheet(model.isPaywallShown, { model.isPaywallShown = false }) { PremiumScreen(PremiumTrigger.SEVERAL_BOTTLES, { model.isPaywallShown = false }, PageExit.CLOSE) }
    model.error?.let { MessageAlert(L("Erreur"), it) { model.error = null } }
}

/** Every label at once: no viewfinder, and the whole photo leaves. */
@Composable
private fun Camera(camera: CameraState, onClose: () -> Unit, onCapture: (ByteArray) -> Unit) = Box(Modifier.fillMaxSize()) {
    CameraView(camera, hasViewfinder = false, onCapture)
    CameraBar(camera, onClose)
    if (!camera.isRefused) Column(Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 32.dp), Arrangement.spacedBy(16.dp), Alignment.CenterHorizontally) {
        CameraGuidancePill(camera.guidance, L("Toutes les étiquettes de face"))
        Shutter(camera.guidance == CameraGuidance.READY, camera.isShooting, onShoot = camera::shoot)
    }
}
