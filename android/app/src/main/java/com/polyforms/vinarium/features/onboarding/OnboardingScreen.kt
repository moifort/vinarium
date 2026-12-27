package com.polyforms.vinarium.features.onboarding

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import com.polyforms.vinarium.shared.track
import kotlinx.coroutines.launch

/** The first-launch setup: the name, the cellar's size, then `onCompleted` once the server has them. */
@Composable
fun OnboardingScreen(onCompleted: () -> Unit) {
    val model = remember { OnboardingViewModel() }
    val scope = rememberCoroutineScope()
    fun goBack() {
        if (!model.isSubmitting) model.step.previous?.let { model.step = it }
    }

    LaunchedEffect(Unit) { track(AnalyticsEvent.OnboardingStarted) }
    BackHandler(enabled = model.step.previous != null) { goBack() }
    AnimatedContent(model.step, Modifier.fillMaxSize().background(Vinarium.colors.groupedBackground), label = "step") { step ->
        when (step) {
            OnboardingStep.WELCOME -> WelcomePage { model.step = OnboardingStep.FIRST_NAME }
            OnboardingStep.FIRST_NAME -> FirstNamePage(
                model.firstName,
                { model.firstName = it },
                onNext = { model.step = OnboardingStep.PRESET },
                onBack = ::goBack,
            )
            OnboardingStep.PRESET -> PresetChoicePage(
                cellarPresets,
                onSelect = {
                    model.select(it)
                    model.step = OnboardingStep.DIMENSIONS
                },
                onBack = ::goBack,
            )
            OnboardingStep.DIMENSIONS -> DimensionsPage(
                model.rows,
                model.cols,
                model.zones,
                onRows = { model.rows = it },
                onCols = { model.cols = it },
                onZones = { model.zones = it },
                onNext = { model.step = OnboardingStep.SUMMARY },
                onBack = ::goBack,
            )
            OnboardingStep.SUMMARY -> SummaryPage(
                model.trimmedFirstName,
                model.rows,
                model.cols,
                model.zones,
                model.isSubmitting,
                onSubmit = { scope.launch { if (model.submit()) onCompleted() } },
                onBack = ::goBack,
            )
        }
    }
    model.error?.let { message ->
        AlertDialog(
            onDismissRequest = { model.error = null },
            confirmButton = { TextButton({ model.error = null }) { Text(L("OK")) } },
            title = { Text(L("Une erreur est survenue")) },
            text = { Text(message) },
        )
    }
}
