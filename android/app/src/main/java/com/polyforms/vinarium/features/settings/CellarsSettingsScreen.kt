package com.polyforms.vinarium.features.settings

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.NewCellarScreen
import com.polyforms.vinarium.features.onboarding.cellarPresets
import com.polyforms.vinarium.features.onboarding.components.pages.DimensionsPage
import com.polyforms.vinarium.features.onboarding.components.pages.PresetChoicePage
import com.polyforms.vinarium.features.settings.CellarReconfigureViewModel.Step
import com.polyforms.vinarium.features.settings.components.pages.CellarSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.CellarsSettingsPage
import com.polyforms.vinarium.features.subscription.PremiumScreen
import com.polyforms.vinarium.features.subscription.PremiumTrigger
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.platform.LocalOnScreen
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.PageExit
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.currentNavigator
import kotlinx.coroutines.launch

@Composable
internal fun CellarsSettingsScreen(initial: List<CellarSummary>?) {
    val navigator = currentNavigator
    val scope = rememberCoroutineScope()
    val model = remember { CellarsSettingsViewModel(initial) }
    LaunchedEffect(Unit) { model.load() }
    var isAdding by remember { mutableStateOf(false) }
    var isPremiumShown by remember { mutableStateOf(false) }
    CellarsSettingsPage(
        model.cellars,
        model.error,
        onOpen = { cellar -> navigator.push { CellarSettingsScreen(cellar, onChanged = { scope.launch { model.load() } }) } },
        onAdd = { isAdding = true },
        onRefresh = model::load,
        onBack = navigator::pop,
    )
    Sheet(isAdding, { isAdding = false }) {
        NewCellarScreen({ isAdding = false }, onPremiumRequired = {
            isAdding = false
            isPremiumShown = true
        }) {
            isAdding = false
            model.add(it)
        }
    }
    Sheet(isPremiumShown, { isPremiumShown = false }) { PremiumScreen(PremiumTrigger.MORE_CELLARS, { isPremiumShown = false }, PageExit.CLOSE) }
}

@Composable
private fun CellarSettingsScreen(cellar: CellarSummary, onChanged: () -> Unit) {
    val navigator = currentNavigator
    val model = remember { CellarSettingsViewModel(cellar) }
    val isOnScreen by rememberUpdatedState(LocalOnScreen.current)
    var isReconfiguring by remember { mutableStateOf(false) }
    // The app's scope: a name typed is saved even when the page is left at once.
    val rename = { accountScope.launch { if (model.rename()) onChanged() } }
    DisposableEffect(Unit) { onDispose { rename() } }
    CellarSettingsPage(
        model.cellar,
        model.name,
        onName = { model.name = it },
        onNameDone = { rename() },
        onReconfigure = { isReconfiguring = true },
        onDelete = {
            accountScope.launch {
                if (model.delete()) {
                    onChanged()
                    // Left meanwhile, the page on top is another one.
                    if (isOnScreen) navigator.pop()
                }
            }
        },
        onBack = navigator::pop,
        isDeleting = model.isDeleting,
    )
    Sheet(isReconfiguring, { isReconfiguring = false }) {
        CellarReconfigureScreen(model.cellar, onClose = { isReconfiguring = false }) {
            model.resized(it)
            onChanged()
        }
    }
    model.error?.let { MessageAlert(L("Une erreur est survenue"), it) { model.error = null } }
}

/** The onboarding's two steps again, for a cellar that already has its size. */
@Composable
internal fun CellarReconfigureScreen(cellar: CellarSummary, onClose: () -> Unit, onSaved: (CellarSettingsInfo) -> Unit) {
    val model = remember { CellarReconfigureViewModel(cellar) }
    val isOnScreen = LocalOnScreen.current
    // Being saved, the grid cannot be left: what it says would be lost.
    BackHandler(enabled = isOnScreen && (model.step == Step.DIMENSIONS || model.isSubmitting)) { if (!model.isSubmitting) model.step = Step.PRESET }
    AnimatedContent(model.step, label = "step") { step ->
        when (step) {
            Step.PRESET -> PresetChoicePage(cellarPresets, { if (model.step == step) model.select(it) }, onClose, backTitle = L("Fermer"), backSymbol = "xmark")
            Step.DIMENSIONS -> DimensionsPage(
                model.rows,
                model.cols,
                model.zones,
                onRows = { model.rows = it },
                onCols = { model.cols = it },
                onZones = { model.zones = it },
                onNext = {
                    accountScope.launch {
                        model.submit()?.let {
                            onSaved(it)
                            onClose()
                        }
                    }
                },
                onBack = { if (!model.isSubmitting) model.step = Step.PRESET },
                nextTitle = L("Enregistrer"),
                isBusy = model.isSubmitting,
            )
        }
    }
    model.error?.let { MessageAlert(L("Une erreur est survenue"), it) { model.error = null } }
    if (model.blockedCount != null) {
        MessageAlert(L("Impossible de réduire la cave"), model.blockedMessage) { model.blockedCount = null }
    }
}
