package com.polyforms.vinarium.features.settings.components.pages

import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.settings.Account
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.molecules.LabeledInfoRow
import com.polyforms.vinarium.shared.components.styles.ActionRow
import com.polyforms.vinarium.shared.components.styles.Chevron
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.ConfirmationAlert
import com.polyforms.vinarium.shared.platform.FormPage
import com.polyforms.vinarium.shared.platform.PageExit

@Composable
fun ProfileSettingsPage(
    account: Account?,
    firstName: String?,
    isLoading: Boolean,
    loadError: String?,
    isDeleting: Boolean,
    deleteError: String?,
    onImportExport: () -> Unit,
    onSignOut: () -> Unit,
    onDelete: () -> Unit,
    onBack: () -> Unit,
    exit: PageExit = PageExit.BACK,
) {
    var isConfirming by remember { mutableStateOf(false) }
    FormPage(L("Profil"), onBack, exit) {
        FormSection(L("Compte"), loadError, footerIsError = true) {
            if (isLoading || !firstName.isNullOrEmpty()) LabeledInfoRow(L("Prénom"), firstName, "person.fill")
            account?.name?.takeIf { it.isNotEmpty() }?.let { LabeledInfoRow(L("Nom"), it, "person.text.rectangle.fill") }
            account?.email?.takeIf { it.isNotEmpty() }?.let { LabeledInfoRow(L("Email"), it, "envelope.fill") }
            account?.let { LabeledInfoRow(L("Identifiant"), it.shortUid, "key.fill") }
            FormRow(divider = false, onClick = onImportExport) {
                Icon(Symbol("square.and.arrow.up.fill"), null, Modifier.size(22.dp), tint = Vinarium.colors.accent)
                Text(L("Importer / Exporter"), Modifier.weight(1f), style = Vinarium.type.body, color = Vinarium.colors.label)
                Chevron()
            }
        }
        FormSection {
            ActionRow(
                L("Se déconnecter"),
                "rectangle.portrait.and.arrow.right",
                enabled = !isDeleting,
                destructive = true,
                centered = true,
                onClick = onSignOut,
            )
        }
        FormSection(
            footer = deleteError ?: L(
                "Supprime définitivement le compte et toutes ses données. Cette action est irréversible. Un abonnement Premium n'est pas résilié : il reste à annuler là où il a été pris, sur Google Play ou l'App Store.",
            ),
            footerIsError = deleteError != null,
        ) {
            ActionRow(L("Supprimer mon compte"), "trash", destructive = true, centered = true, isBusy = isDeleting) { isConfirming = true }
        }
    }
    if (isConfirming) {
        ConfirmationAlert(
            L("Supprimer définitivement le compte ?"),
            L("Toutes les données seront effacées sans possibilité de récupération. Un abonnement Premium éventuel n'est pas résilié et reste à annuler sur Google Play ou l'App Store."),
            confirm = L("Supprimer mon compte"),
            onConfirm = onDelete,
            onDismiss = { isConfirming = false },
        )
    }
}

@Preview
@Composable
private fun ProfileSettingsPagePreview() = PreviewSurface {
    ProfileSettingsPage(Account("a1b2c3d4e5f6", "Camille Martin", "camille@example.com"), "Camille", false, null, false, null, {}, {}, {}, {})
}
