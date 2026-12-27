package com.polyforms.vinarium.features.settings

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.BuildConfig
import com.polyforms.vinarium.features.auth.LocalAuthSession
import com.polyforms.vinarium.features.settings.components.pages.ChangelogDetailPage
import com.polyforms.vinarium.features.settings.components.pages.ChangelogListPage
import com.polyforms.vinarium.features.settings.components.pages.FeedbackPage
import com.polyforms.vinarium.features.settings.components.pages.ProfileSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.SettingsDestination
import com.polyforms.vinarium.features.settings.components.pages.SettingsHomePage
import com.polyforms.vinarium.shared.FeedbackKind
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.appScope
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.molecules.NotPortedYet
import com.polyforms.vinarium.shared.platform.LocalOnScreen
import com.polyforms.vinarium.shared.platform.NavigationStack
import com.polyforms.vinarium.shared.platform.ScreenBar
import com.polyforms.vinarium.shared.platform.SheetHost
import com.polyforms.vinarium.shared.platform.currentNavigator
import com.polyforms.vinarium.shared.sendFeedback
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** The settings, a sheet over the app with a navigation stack of its own. */
@Composable
fun SettingsHomeScreen(onClose: () -> Unit) = NavigationStack {
    val session = LocalAuthSession.current
    val navigator = currentNavigator
    val model = remember { SettingsHomeViewModel() }
    val isOnScreen = LocalOnScreen.current
    var isWriting by remember { mutableStateOf(false) }
    // On each return rather than once: Caves or Partage may have changed what the rows say.
    LaunchedEffect(isOnScreen) { if (isOnScreen) model.load() }
    SheetHost(isWriting, { isWriting = false }, sheet = { FeedbackScreen { isWriting = false } }) {
        SettingsHomePage(
            account = session?.user?.let { user -> user.displayName?.takeIf { it.isNotEmpty() } ?: user.email },
            cellarCount = model.cellars?.size,
            sharedWithCount = model.sharing?.sharedWithCount,
            version = "v${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})",
            onOpen = { destination ->
                when (destination) {
                    SettingsDestination.PROFILE -> navigator.push { ProfileSettingsScreen(model.sharing?.firstName) }
                    SettingsDestination.PREMIUM -> navigator.push { NotPortedScreen("Vinarium Premium") }
                    SettingsDestination.CELLARS -> navigator.push { CellarsSettingsScreen(model.cellars) }
                    SettingsDestination.SHARING -> navigator.push { NotPortedScreen(L("Partage")) }
                    SettingsDestination.CHANGELOG -> navigator.push { ChangelogScreen() }
                    SettingsDestination.FEEDBACK -> isWriting = true
                }
            },
            onClose = onClose,
        )
    }
}

/** A page whose iOS screen comes later in the parity table, and the way back from it. */
@Composable
internal fun NotPortedScreen(title: String) {
    val navigator = currentNavigator
    Column {
        ScreenBar(title, leading = { ToolbarIconButton(L("Retour"), "chevron.left", onClick = navigator::pop) })
        NotPortedYet(title)
    }
}

@Composable
private fun ProfileSettingsScreen(firstName: String?) {
    val session = LocalAuthSession.current
    val navigator = currentNavigator
    val model = remember { ProfileSettingsViewModel(firstName, signOut = { session?.signOut() }) }
    LaunchedEffect(Unit) { model.load() }
    ProfileSettingsPage(
        account = session?.user?.let { Account(it.uid, it.displayName, it.email) },
        firstName = model.firstName,
        isLoading = model.isLoading,
        loadError = model.loadError,
        isDeleting = model.isDeleting,
        deleteError = model.deleteError,
        onImportExport = { navigator.push { ImportExportScreen() } },
        // Both take this screen away before they are done.
        onSignOut = { appScope.launch { session?.signOut() } },
        onDelete = { appScope.launch { model.deleteAccount() } },
        onBack = navigator::pop,
    )
}

@Composable
private fun ChangelogScreen() {
    val navigator = currentNavigator
    val model = remember { ChangelogViewModel() }
    LaunchedEffect(Unit) { if (model.entries == null) model.load() }
    ChangelogListPage(
        model.entries,
        model.isLoaded,
        onOpen = { entry -> navigator.push { ChangelogDetailPage(entry, navigator::pop) } },
        onRefresh = model::load,
        onBack = navigator::pop,
    )
}

@Composable
private fun FeedbackScreen(onClose: () -> Unit) {
    var kind by remember { mutableStateOf(FeedbackKind.BUG) }
    var message by remember { mutableStateOf("") }
    var isSent by remember { mutableStateOf(false) }
    LaunchedEffect(isSent) {
        if (!isSent) return@LaunchedEffect
        delay(2_000)
        onClose()
    }
    FeedbackPage(
        kind,
        message,
        isSent,
        onKind = { kind = it },
        onMessage = { message = it },
        onSend = {
            // Nothing to await: Sentry queues the message and retries by itself.
            if (!isSent) {
                isSent = true
                sendFeedback(kind, message.trim())
            }
        },
        onClose = onClose,
    )
}
