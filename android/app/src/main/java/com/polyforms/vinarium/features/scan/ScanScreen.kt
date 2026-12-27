package com.polyforms.vinarium.features.scan

import android.content.Context
import android.graphics.BitmapFactory
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.features.cellar.CellarPlacementScreen
import com.polyforms.vinarium.features.cellar.SlotTarget
import com.polyforms.vinarium.features.cellar.components.pages.PlacedWine
import com.polyforms.vinarium.features.scan.bottles.BottleScanViewModel
import com.polyforms.vinarium.features.scan.bottles.CasePlacementScreen
import com.polyforms.vinarium.features.scan.bottles.content
import com.polyforms.vinarium.features.scan.components.organisms.CameraDisc
import com.polyforms.vinarium.features.scan.components.organisms.Shutter
import com.polyforms.vinarium.features.scan.components.organisms.ViewfinderOverlay
import com.polyforms.vinarium.features.scan.components.pages.ScanAnalyzingPage
import com.polyforms.vinarium.features.scan.components.pages.ScanConfirmationPage
import com.polyforms.vinarium.features.scan.components.pages.ScanNoResultPage
import com.polyforms.vinarium.features.scan.components.pages.ScanReviewPage
import com.polyforms.vinarium.features.subscription.PremiumScreen
import com.polyforms.vinarium.features.subscription.PremiumTrigger
import com.polyforms.vinarium.features.wines.TastingPlace
import com.polyforms.vinarium.features.wines.places
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.LightStatusBar
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.PageExit
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.jpeg
import com.polyforms.vinarium.shared.platform.placeName
import com.polyforms.vinarium.shared.platform.rememberCurrentLocation
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * One bottle, from the shutter to the slot it goes in (`ScanView.swift`): the camera, then a page over
 * it where the reading, the check, the placement and the confirmation follow one another. Leaving that
 * page falls back to the camera.
 */
@Composable
fun ScanScreen(
    start: ScanStart = ScanStart.Camera,
    /** Typed on the add sheet: it goes with every photo read here. */
    description: String? = null,
    /** The free slot the bottle is scanned for: it goes straight there. */
    slot: SlotTarget? = null,
    /** The cellar the scanner was opened from: the bottle goes there. */
    cellar: ScanCellar? = null,
    onClose: () -> Unit,
    onFinished: (ScanOutcome) -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val model = remember { ScanViewModel(start, description, scope) }
    val camera = remember { CameraState() }
    val here = rememberCurrentLocation()
    var locating by remember { mutableStateOf<Job?>(null) }
    val step = model.step

    fun locate() {
        locating?.cancel()
        locating = scope.launch {
            val found = here() ?: return@launch
            val place = TastingPlace(found.latitude, found.longitude)
            model.location = place
            val name = context.placeName(place.latitude, place.longitude)
            if (name != null && model.location == place) model.location = place.copy(name = name)
        }
    }

    LaunchedEffect(model.isOver) { if (model.isOver) onClose() }
    LaunchedEffect(step) {
        // The place belongs to one photo.
        if (step == ScanStep.Camera) locating?.cancel()
        if (step is ScanStep.Finished) onFinished(step.outcome)
    }
    LightStatusBar()
    Box(Modifier.fillMaxSize().background(Color.Black)) {
        if (model.isCameraLive) {
            CameraView(camera) { jpeg ->
                model.read(jpeg)
                locate()
            }
            if (!camera.isRefused) ViewfinderOverlay(camera.guidance)
            CameraBar(camera, onClose)
            if (!camera.isRefused) Shutter(camera.guidance == CameraGuidance.READY, camera.isShooting, Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 32.dp), camera::shoot)
        }
        FlowPage(step != ScanStep.Camera) { ScanFlow(model, step, slot, cellar, context) }
    }
    Sheet(model.isPaywallShown, model::dismissPaywall) { PremiumScreen(PremiumTrigger.SCAN_ALLOWANCE_SPENT, model::dismissPaywall, PageExit.CLOSE) }
    model.error?.let { MessageAlert(L("Erreur"), it, model::dismissError) }
}

/** The page the flow runs in, risen over the camera and rounded under the status bar. */
@Composable
private fun FlowPage(isShown: Boolean, content: @Composable () -> Unit) = AnimatedVisibility(isShown, enter = slideInVertically { it }, exit = slideOutVertically { it }) {
    Box(
        Modifier.fillMaxSize().statusBarsPadding().consumeWindowInsets(WindowInsets.statusBars).clip(RoundedCornerShape(topStart = 38.dp, topEnd = 38.dp)).background(Vinarium.colors.background),
    ) { content() }
}

@Composable
private fun ScanFlow(model: ScanViewModel, current: ScanStep, slot: SlotTarget?, cellar: ScanCellar?, context: Context) {
    // What was on the page stays on it while it slides away.
    var shown by remember { mutableStateOf(current) }
    if (current != ScanStep.Camera) shown = current
    BackHandler(current == ScanStep.Analyzing || current == ScanStep.NoResult || current is ScanStep.Placing, model::reset)
    AnimatedContent(shown, transitionSpec = { fadeIn(tween(350)) togetherWith fadeOut(tween(350)) }, contentKey = { it::class }, label = "scan") { step ->
        when (step) {
            ScanStep.Camera, is ScanStep.Finished -> Box(Modifier.fillMaxSize())
            ScanStep.Analyzing -> ScanAnalyzingPage()
            ScanStep.NoResult -> ScanNoResultPage(model.isTextStart, model::reset)
            is ScanStep.Review -> {
                val photo by produceState<ImageBitmap?>(null, step.photo) {
                    value = step.photo?.let { withContext(Dispatchers.Default) { BitmapFactory.decodeByteArray(it, 0, it.size)?.asImageBitmap() } }
                }
                ScanReviewPage(
                    step.result, photo, model.enrichment, model.isSaving, model.location, cellar, context::places, BottleScanViewModel.MAX_BOTTLES, onSubmit = model::submit, onCancel = model::reset,
                )
            }
            is ScanStep.Placing -> CellarPlacementScreen(
                PlacedWine(step.wine.id, step.wine.name, step.wine.beverageType, step.wine.color, step.wine.vintage), slot, cellar?.cellar, onCancel = model::reset,
            ) { model.placed(step.wine, it) }
            is ScanStep.PlacingCase -> CasePlacementScreen(step.bottles, cellar?.cellar, slot?.cellarID) { isPlaced -> model.finish(if (isPlaced) ScanOutcome.ADDED_TO_CELLAR else ScanOutcome.ADDED) }
            is ScanStep.Confirmed -> {
                val finish = { model.finish(ScanOutcome.ADDED_TO_CELLAR) }
                BackHandler(onBack = finish)
                ScanConfirmationPage(step.wine.name, step.wine.beverageType, step.wine.color, step.place, finish)
            }
        }
    }
}

/** The way out of the camera, and its torch. */
@Composable
internal fun CameraBar(camera: CameraState, onClose: () -> Unit) = Row(Modifier.fillMaxWidth().statusBarsPadding().padding(16.dp), Arrangement.SpaceBetween) {
    CameraDisc(L("Fermer"), "xmark", onClick = onClose)
    if (camera.hasTorch) CameraDisc(L("Lampe"), if (camera.isTorchOn) "bolt.fill" else "bolt.slash.fill", camera.isTorchOn) { camera.isTorchOn = !camera.isTorchOn }
}
