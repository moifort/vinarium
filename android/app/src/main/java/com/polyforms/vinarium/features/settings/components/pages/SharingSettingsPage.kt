package com.polyforms.vinarium.features.settings.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.settings.Household
import com.polyforms.vinarium.features.settings.HouseholdInvite
import com.polyforms.vinarium.features.settings.HouseholdMember
import com.polyforms.vinarium.features.settings.components.molecules.InvitationCode
import com.polyforms.vinarium.features.settings.components.molecules.InviteCodeCard
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.ActionRow
import com.polyforms.vinarium.shared.components.styles.FieldRow
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.ConfirmationAlert
import com.polyforms.vinarium.shared.platform.FormPage
import com.polyforms.vinarium.shared.platform.LoadingState
import com.polyforms.vinarium.shared.platform.SheetBar
import com.polyforms.vinarium.shared.platform.blocksTouches
import java.time.Instant

sealed interface SharingAction {
    data object Invite : SharingAction
    data class Join(val code: String) : SharingAction
    data class Remove(val member: HouseholdMember) : SharingAction
    data class Revoke(val code: String) : SharingAction
    data class Copy(val code: String) : SharingAction
    data class Mail(val code: String) : SharingAction
}

/** Who shares the cellar: a household to open or to join, or its members and its codes (`SharingSettingsView.swift`). */
@Composable
fun SharingSettingsPage(household: Household?, isLoading: Boolean, loadError: String?, isWorking: Boolean, onRefresh: suspend () -> Unit, onBack: () -> Unit, onAction: (SharingAction) -> Unit) {
    val colors = Vinarium.colors
    var removing by remember { mutableStateOf<HouseholdMember?>(null) }
    var revoking by remember { mutableStateOf<String?>(null) }
    Box {
        FormPage(L("Partage"), onBack, onRefresh = onRefresh) {
            if (isLoading) {
                LoadingState(Modifier.heightIn(min = 240.dp))
                return@FormPage
            }
            FormSection {
                Text(
                    L("Les membres du foyer voient les bouteilles de la cave commune et l’historique des entrées et sorties. Ils peuvent aussi voir les notes, les commentaires et les favoris sur ces bouteilles."),
                    Modifier.padding(16.dp), style = Vinarium.type.subheadline, color = colors.secondaryLabel,
                )
            }
            if (household != null) Members(household, onRemove = { removing = it }, onRevoke = { revoking = it }, onAction) else NoHousehold(isWorking, onAction)
            if (loadError != null) Text(loadError, Modifier.padding(horizontal = 32.dp), style = Vinarium.type.body, color = colors.red)
        }
        if (isWorking) Box(Modifier.matchParentSize().background(Color.Black.copy(alpha = 0.1f)).blocksTouches(true), Alignment.Center) { CircularProgressIndicator(Modifier.size(28.dp), color = colors.secondaryLabel, strokeWidth = 3.dp) }
    }
    removing?.let { member ->
        ConfirmationAlert(L("Retirer ce membre ?"), L("%@ n'aura plus accès à la cave commune.", member.name), L("Retirer %@", member.name), { onAction(SharingAction.Remove(member)) }) { removing = null }
    }
    revoking?.let { code ->
        ConfirmationAlert(L("Révoquer ce code ?"), L("Le code ne pourra plus être utilisé pour rejoindre le foyer."), L("Révoquer"), { onAction(SharingAction.Revoke(code)) }) { revoking = null }
    }
}

@Composable
private fun NoHousehold(isWorking: Boolean, onAction: (SharingAction) -> Unit) {
    var code by remember { mutableStateOf("") }
    FormSection(L("Inviter quelqu'un")) { ActionRow(L("Générer un code d'invitation"), null, divider = false) { onAction(SharingAction.Invite) } }
    FormSection(L("Rejoindre un foyer")) {
        FieldRow(code, { code = it }, L("Code d'invitation"), capitalization = KeyboardCapitalization.Characters)
        ActionRow(L("Rejoindre le foyer"), null, enabled = code.isNotBlank(), divider = false, isBusy = isWorking) { onAction(SharingAction.Join(code)) }
    }
}

@Composable
private fun Members(household: Household, onRemove: (HouseholdMember) -> Unit, onRevoke: (String) -> Unit, onAction: (SharingAction) -> Unit) {
    val colors = Vinarium.colors
    FormSection(L("Membres du foyer")) {
        for (member in household.members) FormRow(divider = member != household.members.last()) {
            Icon(Symbol(if (member.isOwner) "crown.fill" else "person.fill"), null, Modifier.size(24.dp), tint = if (member.isOwner) colors.orange else colors.secondaryLabel)
            Column(Modifier.weight(1f), Arrangement.spacedBy(1.dp)) {
                Text(member.name, style = Vinarium.type.body, color = colors.label)
                if (member.isMe) Text(L("Vous"), style = Vinarium.type.caption, color = colors.secondaryLabel)
            }
            if (household.isMine && !member.isMe) Box(Modifier.size(44.dp).plainClickable { onRemove(member) }, Alignment.Center) {
                Icon(Symbol("minus.circle"), L("Retirer %@", member.name), Modifier.size(24.dp), tint = colors.red)
            }
        }
    }
    FormSection(L("Invitations")) {
        if (household.invitations.isEmpty()) FormRow(divider = false) { Text(L("Aucun code actif"), style = Vinarium.type.body, color = colors.secondaryLabel) }
        for (invite in household.invitations) key(invite.code) {
            InviteCodeCard(invite.code, invite.expiryText(), { onAction(SharingAction.Copy(invite.code)) }, { onAction(SharingAction.Mail(invite.code)) }) { onRevoke(invite.code) }
            if (invite != household.invitations.last()) VinariumDivider(Modifier.padding(start = 16.dp))
        }
    }
    FormSection { ActionRow(L("Générer un nouveau code"), "plus", divider = false) { onAction(SharingAction.Invite) } }
}

/** The page an invitation link opens: its code, what is shared, then the way in. */
@Composable
fun JoinHouseholdPage(code: String, isJoining: Boolean, hasJoined: Boolean, error: String?, onJoin: () -> Unit, onClose: () -> Unit) = Column(Modifier.fillMaxWidth()) {
    SheetBar(L("Rejoindre un foyer"), leading = { ToolbarIconButton(if (hasJoined) L("Terminé") else L("Annuler"), "xmark", onClick = onClose) })
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(vertical = 16.dp), Arrangement.spacedBy(24.dp)) {
        FormSection(
            L("Code d'invitation"),
            L("En rejoignant ce foyer, vous partagez les bouteilles de la cave commune et l’historique des entrées et sorties. Les autres membres peuvent aussi voir vos notes, vos commentaires et vos favoris sur ces bouteilles."),
        ) { InvitationCode(code, Modifier.padding(vertical = 12.dp)) }
        if (hasJoined) FormSection {
            FormRow(divider = false) {
                Icon(Symbol("checkmark.circle.fill"), null, Modifier.size(24.dp), tint = Vinarium.colors.green)
                Text(L("Vous avez rejoint le foyer"), style = Vinarium.type.body, color = Vinarium.colors.green)
            }
        } else FormSection(footer = error, footerIsError = true) { ActionRow(L("Rejoindre le foyer"), null, divider = false, isBusy = isJoining, onClick = onJoin) }
    }
}

@Preview
@Composable
private fun SharingSettingsPagePreview() = PreviewSurface { SharingSettingsPage(householdPreview, false, null, false, {}, {}) {} }

@Preview
@Composable
private fun JoinHouseholdPagePreview() = PreviewSurface { JoinHouseholdPage("K7M2QX", false, false, null, {}) {} }

internal val householdPreview = Household(
    listOf(HouseholdMember("1", "Camille", isOwner = true, isMe = true), HouseholdMember("2", "Julien")),
    listOf(HouseholdInvite("K7M2QX", Instant.parse("2027-01-03T12:00:00Z"))),
)
