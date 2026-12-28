package com.polyforms.vinarium.features.onboarding

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import com.polyforms.vinarium.features.onboarding.components.pages.DimensionsPage
import com.polyforms.vinarium.features.onboarding.components.pages.FirstNamePage
import com.polyforms.vinarium.features.onboarding.components.pages.PresetChoicePage
import com.polyforms.vinarium.features.onboarding.components.pages.SummaryPage
import com.polyforms.vinarium.features.onboarding.components.pages.WelcomePage
import com.polyforms.vinarium.shared.AnalyticsEvent
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.track
import kotlinx.coroutines.launch

/** The first-launch setup: the name, the cellar's size, then `onCompleted` once the server has them. */
@Composable
fun OnboardingScreen(onCompleted: () -> Unit) {
    val model = remember { OnboardingViewModel() }
    val scope = rememberCoroutineScope()
    // A page fading out still takes taps: only the step in place moves the setup.
    fun leave(step: OnboardingStep, to: OnboardingStep?) {
        if (model.step == step && !model.isSubmitting && to != null) model.step = to
    }

    LaunchedEffect(Unit) { track(AnalyticsEvent.OnboardingStarted) }
    BackHandler(enabled = model.step.previous != null) { leave(model.step, model.step.previous) }
    AnimatedContent(model.step, Modifier.fillMaxSize().background(Vinarium.colors.groupedBackground), label = "step") { step ->
        when (step) {
            OnboardingStep.WELCOME -> WelcomePage { leave(step, OnboardingStep.FIRST_NAME) }
            OnboardingStep.FIRST_NAME -> FirstNamePage(
                model.firstName,
                { model.firstName = it },
                onNext = { leave(step, OnboardingStep.PRESET) },
                onBack = { leave(step, step.previous) },
            )
            OnboardingStep.PRESET -> PresetChoicePage(
                cellarPresets,
                onSelect = {
                    if (model.step == step) model.select(it)
                    leave(step, OnboardingStep.DIMENSIONS)
                },
                onBack = { leave(step, step.previous) },
            )
            OnboardingStep.DIMENSIONS -> DimensionsPage(
                model.rows,
                model.cols,
                model.zones,
                onRows = { model.rows = it },
                onCols = { model.cols = it },
                onZones = { model.zones = it },
                onNext = { leave(step, OnboardingStep.SUMMARY) },
                onBack = { leave(step, step.previous) },
            )
            OnboardingStep.SUMMARY -> SummaryPage(
                model.trimmedFirstName,
                model.rows,
                model.cols,
                model.zones,
                model.isSubmitting,
                onSubmit = { scope.launch { if (model.submit()) onCompleted() } },
                onBack = { leave(step, step.previous) },
            )
        }
    }
    model.error?.let { MessageAlert(L("Une erreur est survenue"), it) { model.error = null } }
}
