package com.polyforms.vinarium

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.polyforms.vinarium.features.auth.components.pages.LoginPage
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.shell.LaunchCurtain
import com.polyforms.vinarium.shared.shell.UpdateRequiredView

/** The pages a debug build opens by name, drawn from fixtures: a capture never waits on a sign-in. */
@Composable
fun DebugPreviews(name: String) {
    Box(Modifier.fillMaxSize().background(Vinarium.colors.background)) {
        when (name) {
            "login" -> LoginPage(isSigningIn = false, error = null, onSignIn = {})
            "curtain" -> LaunchCurtain()
            "update" -> UpdateRequiredView(storeURL = "")
            "app" -> ContentView()
            else -> error("No preview named $name")
        }
    }
}
