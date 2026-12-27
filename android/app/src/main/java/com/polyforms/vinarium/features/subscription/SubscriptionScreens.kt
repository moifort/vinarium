package com.polyforms.vinarium.features.subscription

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.settings.ImportExportScreen
import com.polyforms.vinarium.features.settings.JoinHouseholdSheet
import com.polyforms.vinarium.features.settings.ProfileSettingsScreen
import com.polyforms.vinarium.features.subscription.components.pages.PremiumPage
import com.polyforms.vinarium.features.subscription.components.pages.SubscriptionWallPage
import com.polyforms.vinarium.features.subscription.components.pages.WallAction
import com.polyforms.vinarium.features.subscription.components.pages.WallKind
import com.polyforms.vinarium.shared.AnalyticsEvent
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.NavigationStack
import com.polyforms.vinarium.shared.platform.PageExit
import com.polyforms.vinarium.shared.platform.ScreenBar
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.track
import kotlinx.coroutines.launch

private enum class WallSheet { ACCOUNT, EXPORT }

/** The wall in front of the app while the account holds no plan. */
@Composable
fun SubscriptionWallScreen(store: SubscriptionStore, isRevealed: Boolean, joinCode: String? = null, onJoinClosed: () -> Unit = {}) {
    val scope = rememberCoroutineScope()
    var sheet by remember { mutableStateOf<WallSheet?>(null) }
    LaunchedEffect(Unit) { track(AnalyticsEvent.PaywallShown("wall")) }
    SubscriptionWallPage(
        // No store to say the free month is still open: the plans as they are.
        WallKind.LAPSED,
        store.offers,
        store.yearlySavings,
        keepsCellar = store.hasHeldPlan,
        isRevealed = isRevealed,
        isLoading = store.isLoading,
        onAction = { action ->
            when (action) {
                is WallAction.Buy -> Unit
                WallAction.Restore -> scope.launch { store.restore() }
                WallAction.Retry -> scope.launch { store.refresh() }
                WallAction.Browse -> store.browse()
                WallAction.Export -> sheet = WallSheet.EXPORT
                WallAction.Account -> sheet = WallSheet.ACCOUNT
            }
        },
    )
    Sheet(sheet, { sheet = null }) { shown ->
        NavigationStack {
            when (shown) {
                WallSheet.ACCOUNT -> ProfileSettingsScreen(null, PageExit.CLOSE) { sheet = null }
                WallSheet.EXPORT -> ImportExportScreen(allowsImport = false, PageExit.CLOSE) { sheet = null }
            }
        }
    }
    // The household may hold a plan: the wall then lifts.
    JoinHouseholdSheet(joinCode, onJoinClosed) { scope.launch { store.refresh() } }
    store.message?.let { MessageAlert(L("Achat impossible"), it) { store.message = null } }
}

/** The offer, pushed from the settings or over a task that needs a plan. */
@Composable
fun PremiumScreen(trigger: PremiumTrigger, onExit: () -> Unit, exit: PageExit = PageExit.BACK) {
    val store = LocalSubscriptions.current
    val scope = rememberCoroutineScope()
    LaunchedEffect(Unit) {
        track(AnalyticsEvent.PaywallShown(trigger.analyticsName))
        store?.refresh()
    }
    Column(Modifier.fillMaxSize().background(Vinarium.colors.background)) {
        ScreenBar("", leading = { ToolbarIconButton(exit.label, exit.symbol, onClick = onExit) })
        PremiumPage(
            trigger,
            store?.offers.orEmpty(),
            store?.yearlySavings,
            isLoading = store?.isLoading == true,
            isPurchasing = false,
            onBuy = {},
            onRestore = { scope.launch { store?.restore() } },
        )
    }
    store?.message?.let { MessageAlert(L("Achat impossible"), it) { store.message = null } }
}
