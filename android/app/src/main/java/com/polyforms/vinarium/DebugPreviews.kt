package com.polyforms.vinarium

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.polyforms.vinarium.features.auth.components.pages.LoginPage
import com.polyforms.vinarium.features.onboarding.cellarPresets
import com.polyforms.vinarium.features.onboarding.components.pages.DimensionsPage
import com.polyforms.vinarium.features.onboarding.components.pages.FirstNamePage
import com.polyforms.vinarium.features.onboarding.components.pages.PresetChoicePage
import com.polyforms.vinarium.features.onboarding.components.pages.SummaryPage
import com.polyforms.vinarium.features.onboarding.components.pages.WelcomePage
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.shell.LaunchCurtain
import com.polyforms.vinarium.shared.shell.UpdateRequiredView

/** The pages a debug build opens by name, drawn from fixtures: a capture never waits on a sign-in. */
@Composable
fun DebugPreviews(name: String) {
    Box(Modifier.fillMaxSize().background(if (name.startsWith("onboarding")) Vinarium.colors.groupedBackground else Vinarium.colors.background)) {
        when (name) {
            "login" -> LoginPage(isSigningIn = false, error = null, onSignIn = {})
            "curtain" -> LaunchCurtain()
            "update" -> UpdateRequiredView(storeURL = "")
            "onboarding-welcome" -> WelcomePage {}
            "onboarding-name" -> FirstNamePage("Camille", {}, {}, {})
            "onboarding-preset" -> PresetChoicePage(cellarPresets, {}, {})
            "onboarding-dimensions" -> DimensionsPage(12, 6, 2, {}, {}, {}, {}, {})
            "onboarding-summary" -> SummaryPage("Camille", 12, 6, 2, isSubmitting = false, {}, {})
            "app" -> ContentView()
            else -> error("No preview named $name")
        }
    }
}
