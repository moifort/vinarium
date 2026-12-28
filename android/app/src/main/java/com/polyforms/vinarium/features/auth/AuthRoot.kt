package com.polyforms.vinarium.features.auth

import android.os.SystemClock
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.colorResource
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import com.polyforms.vinarium.ContentView
import com.polyforms.vinarium.R
import com.polyforms.vinarium.features.onboarding.OnboardingGate
import com.polyforms.vinarium.features.onboarding.OnboardingScreen
import com.polyforms.vinarium.features.settings.JoinHouseholdSheet
import com.polyforms.vinarium.features.subscription.LocalSubscriptions
import com.polyforms.vinarium.features.subscription.SubscriptionStore
import com.polyforms.vinarium.features.subscription.SubscriptionWallScreen
import com.polyforms.vinarium.features.wines.KnownPeople
import com.polyforms.vinarium.features.wines.LocalKnownPeople
import com.polyforms.vinarium.shared.DataChanges
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.ReadOnlyCellar
import com.polyforms.vinarium.shared.components.molecules.EmptyState
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.services.AppSupportGate
import com.polyforms.vinarium.shared.shell.CURTAIN_HOLD_MS
import com.polyforms.vinarium.shared.shell.CURTAIN_REVEAL_MS
import com.polyforms.vinarium.shared.shell.LaunchCurtain
import com.polyforms.vinarium.shared.shell.UpdateRequiredView
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private enum class Curtain { HOLDING, REVEALING, LIFTED }

/** The root: the update gate, the sign-in, the launch query, then the onboarding, the wall or the app. */
@Composable
fun AuthRoot(/** An invitation opened from its link, kept until the app is ready for it. */ joinCode: String? = null, onJoinClosed: () -> Unit = {}) {
    val session = remember { AuthSession() }
    // One gate and one subscription per account: another one signing in never sees a frame of the previous one's app.
    val account = session.user?.uid
    val subscriptions = remember(account) { SubscriptionStore().apply { stopBrowsing() } }
    val gate = remember(account) { account?.let { uid -> OnboardingGate(uid, onLaunch = { subscriptions.adopt(it.hasPlan, it.hasHeldPlan) }) } }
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
    LaunchedEffect(account) { KnownPeople.shared.open(account) }
    LaunchedEffect(Unit) { DataChanges.notices.collect { KnownPeople.shared.markStale() } }
    LaunchedEffect(subscriptions) { ReadOnlyCellar.refusals.collect { subscriptions.stopBrowsing() } }

    val update = support.state as? AppSupportGate.State.UpdateRequired
    val curtain = curtainOver(isSettled = update != null || gate == null || gate.state != OnboardingGate.State.Loading)
    Box(Modifier.fillMaxSize().background(Vinarium.colors.background)) {
        CompositionLocalProvider(LocalAuthSession provides session, LocalSubscriptions provides subscriptions, LocalKnownPeople provides KnownPeople.shared) {
            when {
                update != null -> UpdateRequiredView(update.storeURL)
                gate == null -> LoginScreen()
                else -> when (val state = gate.state) {
                    // Behind the curtain, in its colour: no flash of another ground when it comes down again.
                    OnboardingGate.State.Loading -> Box(Modifier.fillMaxSize().background(colorResource(R.color.launch_background)))
                    OnboardingGate.State.OnboardingRequired -> OnboardingScreen(onCompleted = gate::markCompleted)
                    OnboardingGate.State.Ready -> {
                        if (subscriptions.isWalled) SubscriptionWallScreen(subscriptions, isRevealed = curtain != Curtain.HOLDING) else ContentView()
                        // Over both: the household may hold a plan, and the wall then lifts under the sheet.
                        JoinHouseholdSheet(joinCode, onJoinClosed) { scope.launch { subscriptions.refresh() } }
                    }
                    is OnboardingGate.State.Failed ->
                        EmptyState("wifi.slash", L("Connexion impossible"), state.message, action = L("Réessayer")) { attempt++ }
                }
            }
        }
        if (curtain != Curtain.LIFTED) LaunchCurtain(isRevealing = curtain == Curtain.REVEALING)
    }
}

/**
 * The opening's curtain: it lifts once the screen behind it is settled and it has held long enough,
 * and comes down again when a sign-in starts a launch query, or `isSettled` is lost while it lifts.
 */
@Composable
private fun curtainOver(isSettled: Boolean): Curtain {
    var curtain by remember { mutableStateOf(Curtain.HOLDING) }
    var loweredAt by remember { mutableLongStateOf(SystemClock.uptimeMillis()) }
    LaunchedEffect(isSettled) {
        if (!isSettled) {
            if (curtain != Curtain.HOLDING) loweredAt = SystemClock.uptimeMillis()
            curtain = Curtain.HOLDING
            return@LaunchedEffect
        }
        if (curtain == Curtain.LIFTED) return@LaunchedEffect
        delay(CURTAIN_HOLD_MS - (SystemClock.uptimeMillis() - loweredAt))
        curtain = Curtain.REVEALING
        delay(CURTAIN_REVEAL_MS.toLong())
        curtain = Curtain.LIFTED
    }
    return curtain
}
