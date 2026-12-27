package com.polyforms.vinarium.features.auth

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.background
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import com.polyforms.vinarium.ContentView
import com.polyforms.vinarium.features.onboarding.OnboardingGate
import com.polyforms.vinarium.features.onboarding.OnboardingScreen
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.molecules.EmptyState
import com.polyforms.vinarium.shared.components.molecules.NotPortedYet
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.services.AppSupportGate
import com.polyforms.vinarium.shared.shell.LaunchCurtain
import com.polyforms.vinarium.shared.shell.UpdateRequiredView
import kotlinx.coroutines.launch

/** The root: the update gate, the sign-in, the launch query, then the onboarding, the wall or the app. */
@Composable
fun AuthRoot() {
    val session = remember { AuthSession() }
    // One gate per account: another one signing in never sees a frame of the previous one's app.
    val account = session.user?.uid
    val gate = remember(account) { account?.let { OnboardingGate(it) } }
    val support = remember { AppSupportGate() }
    val scope = rememberCoroutineScope()

    DisposableEffect(session) {
        session.start()
        onDispose { session.stop() }
    }
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { scope.launch { support.check() } }
    // Counted by gate: signing out, another account or another try calls off the read under way.
    var attempt by remember(gate) { mutableIntStateOf(0) }
    LaunchedEffect(gate, attempt) { gate?.refresh() }

    Box(Modifier.fillMaxSize().background(Vinarium.colors.background)) {
        val update = support.state as? AppSupportGate.State.UpdateRequired
        when {
            update != null -> UpdateRequiredView(update.storeURL)
            gate == null -> LoginScreen()
            else -> when (val state = gate.state) {
                OnboardingGate.State.Loading -> LaunchCurtain()
                OnboardingGate.State.OnboardingRequired -> OnboardingScreen(onCompleted = gate::markCompleted)
                OnboardingGate.State.Walled -> NotPortedYet(L("Abonnement"))
                OnboardingGate.State.Ready -> CompositionLocalProvider(LocalAuthSession provides session) { ContentView() }
                is OnboardingGate.State.Failed ->
                    EmptyState("wifi.slash", L("Connexion impossible"), state.message, action = L("Réessayer")) { attempt++ }
            }
        }
    }
}
