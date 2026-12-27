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
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.onboarding.cellarPresets
import com.polyforms.vinarium.features.onboarding.components.pages.DimensionsPage
import com.polyforms.vinarium.features.onboarding.components.pages.PresetChoicePage
import com.polyforms.vinarium.features.settings.CellarReconfigureViewModel.Step
import com.polyforms.vinarium.features.settings.components.pages.CellarSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.CellarsSettingsPage
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.appScope
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.SheetHost
import com.polyforms.vinarium.shared.platform.currentNavigator
import kotlinx.coroutines.launch

@Composable
internal fun CellarsSettingsScreen(initial: List<CellarSummary>?) {
    val navigator = currentNavigator
    val scope = rememberCoroutineScope()
    val model = remember { CellarsSettingsViewModel(initial) }
    LaunchedEffect(Unit) { model.load() }
    CellarsSettingsPage(
        model.cellars,
        model.error,
        onOpen = { cellar -> navigator.push { CellarSettingsScreen(cellar, onChanged = { scope.launch { model.load() } }) } },
        onAdd = { navigator.push { NotPortedScreen(L("Nouvelle cave")) } },
        onRefresh = model::load,
        onBack = navigator::pop,
    )
}

@Composable
private fun CellarSettingsScreen(cellar: CellarSummary, onChanged: () -> Unit) {
    val navigator = currentNavigator
    val model = remember { CellarSettingsViewModel(cellar) }
    var isReconfiguring by remember { mutableStateOf(false) }
    // The app's scope: a name typed is saved even when the page is left at once.
    val rename = { appScope.launch { if (model.rename()) onChanged() } }
    DisposableEffect(Unit) { onDispose { rename() } }
    SheetHost(
        isReconfiguring,
        { isReconfiguring = false },
        sheet = {
            CellarReconfigureScreen(model.cellar, onClose = { isReconfiguring = false }) {
                model.resized(it)
                onChanged()
            }
        },
    ) {
        CellarSettingsPage(
            model.cellar,
            model.name,
            onName = { model.name = it },
            onNameDone = { rename() },
            onReconfigure = { isReconfiguring = true },
            onDelete = {
                appScope.launch {
                    if (model.delete()) {
                        onChanged()
                        navigator.pop()
                    }
                }
            },
            onBack = navigator::pop,
        )
    }
    model.error?.let { MessageAlert(L("Une erreur est survenue"), it) { model.error = null } }
}

/** The onboarding's two steps again, for a cellar that already has its size. */
@Composable
private fun CellarReconfigureScreen(cellar: CellarSummary, onClose: () -> Unit, onSaved: (CellarSettingsInfo) -> Unit) {
    val model = remember { CellarReconfigureViewModel(cellar) }
    BackHandler(enabled = model.step == Step.DIMENSIONS) { if (!model.isSubmitting) model.step = Step.PRESET }
    AnimatedContent(model.step, label = "step") { step ->
        when (step) {
            Step.PRESET -> PresetChoicePage(cellarPresets, model::select, onClose, backTitle = L("Fermer"), backSymbol = "xmark")
            Step.DIMENSIONS -> DimensionsPage(
                model.rows,
                model.cols,
                model.zones,
                onRows = { model.rows = it },
                onCols = { model.cols = it },
                onZones = { model.zones = it },
                onNext = {
                    appScope.launch {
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
