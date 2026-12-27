package com.polyforms.vinarium.features.settings

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.platform.LocalContext
import com.polyforms.vinarium.features.settings.components.pages.JoinHouseholdPage
import com.polyforms.vinarium.features.settings.components.pages.SharingAction
import com.polyforms.vinarium.features.settings.components.pages.SharingSettingsPage
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.composeMail
import com.polyforms.vinarium.shared.platform.copyText
import com.polyforms.vinarium.shared.platform.currentNavigator
import kotlinx.coroutines.launch

/** The sharing page of the settings, from what their rows already loaded. */
@Composable
internal fun SharingSettingsScreen(initial: SharingSummary?) {
    val navigator = currentNavigator
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val model = remember { SharingViewModel(initial) }
    LaunchedEffect(Unit) { model.load() }
    SharingSettingsPage(model.sharing?.household, model.isLoading, model.loadError, model.isWorking, onRefresh = model::load, onBack = navigator::pop) { action ->
        when (action) {
            SharingAction.Invite -> scope.launch { model.invite() }
            is SharingAction.Join -> scope.launch { model.join(action.code) }
            is SharingAction.Remove -> scope.launch { model.remove(action.member.userID) }
            is SharingAction.Revoke -> scope.launch { model.revoke(action.code) }
            is SharingAction.Copy -> context.copyText(InvitationLink.url(action.code))
            is SharingAction.Mail -> context.composeMail(InvitationLink.mailSubject, InvitationLink.mailBody(action.code))
        }
    }
    model.error?.let { MessageAlert(L("Erreur"), it) { model.error = null } }
}

/** The page an invitation link opens, over the app or over the wall. */
@Composable
fun JoinHouseholdSheet(code: String?, onClose: () -> Unit, onJoined: () -> Unit = {}) {
    Sheet(code, onClose) { shown ->
        val model = remember(shown) { JoinHouseholdViewModel(shown) }
        JoinHouseholdPage(shown, model.isJoining, model.hasJoined, model.error, onJoin = {
            // The app's scope: an answer on its way counts even if the sheet goes.
            accountScope.launch {
                model.join()
                if (model.hasJoined) onJoined()
            }
        }, onClose)
    }
}
