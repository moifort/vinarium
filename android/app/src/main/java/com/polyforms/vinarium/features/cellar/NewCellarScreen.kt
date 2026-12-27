package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.features.cellar.NewCellarViewModel.Step
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import com.polyforms.vinarium.features.cellar.components.pages.CellarLayoutPage
import com.polyforms.vinarium.features.cellar.components.pages.CellarNamePage
import com.polyforms.vinarium.features.onboarding.cellarPresets
import com.polyforms.vinarium.features.onboarding.components.pages.DimensionsPage
import com.polyforms.vinarium.features.onboarding.components.pages.PresetChoicePage
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.platform.MessageAlert
import kotlinx.coroutines.launch

/** Adds a cellar to the household, in a sheet. */
@Composable
fun NewCellarScreen(onClose: () -> Unit, onPremiumRequired: () -> Unit, onCreated: (CellarSummary) -> Unit) {
    val model = remember { NewCellarViewModel() }
    val submit = { isOpen: Boolean ->
        accountScope.launch {
            when (val outcome = model.submit(isOpen)) {
                is NewCellarViewModel.Outcome.Created -> onCreated(outcome.cellar)
                NewCellarViewModel.Outcome.PremiumRequired -> onPremiumRequired()
                NewCellarViewModel.Outcome.Failed -> Unit
            }
        }
        Unit
    }
    BackHandler(enabled = model.step != Step.NAME || model.isSubmitting, model::back)
    AnimatedContent(model.step, label = "step") { step ->
        when (step) {
            Step.NAME -> CellarNamePage(model.name, { model.name = it }, model::next, onClose)
            Step.LAYOUT -> CellarLayoutPage(model.trimmedName, model.isSubmitting, { submit(true) }, model::next, model::back)
            Step.PRESET -> PresetChoicePage(cellarPresets, { if (model.step == step) model.select(it) }, model::back)
            Step.DIMENSIONS -> DimensionsPage(
                model.rows, model.cols, model.zones, { model.rows = it }, { model.cols = it }, { model.zones = it }, onNext = { submit(false) }, onBack = model::back,
                nextTitle = L("Créer la cave"), isBusy = model.isSubmitting,
            )
        }
    }
    model.error?.let { MessageAlert(L("Une erreur est survenue"), it) { model.error = null } }
}
