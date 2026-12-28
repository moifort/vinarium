package com.polyforms.vinarium.features.settings.components.pages

import androidx.compose.runtime.Composable
import androidx.compose.ui.tooling.preview.Preview
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.settings.components.molecules.SettingsRow
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.FormPage
import com.polyforms.vinarium.shared.platform.PageExit

enum class SettingsDestination { PROFILE, PREMIUM, CELLARS, SHARING, CHANGELOG, FEEDBACK }

@Composable
fun SettingsHomePage(
    account: String?,
    /** Null until loaded: no subtitle rather than a wrong count. */
    cellarCount: Int?,
    sharedWithCount: Int?,
    version: String,
    /** Null until the server said. */
    isPremium: Boolean?,
    onOpen: (SettingsDestination) -> Unit,
    onClose: () -> Unit,
) {
    val colors = Vinarium.colors
    FormPage(L("Réglages"), onClose, PageExit.CLOSE) {
        FormSection {
            SettingsRow("person.crop.circle.fill", L("Profil"), account, colors.blue) { onOpen(SettingsDestination.PROFILE) }
            SettingsRow("sparkles", if (isPremium == true) "Vinarium Premium" else L("Découvrir Premium"), subscriptionText(isPremium), colors.orange) { onOpen(SettingsDestination.PREMIUM) }
            SettingsRow("square.grid.3x3.fill", L("Caves"), cellarCount?.let { L("%lld caves", it) }, colors.brown) { onOpen(SettingsDestination.CELLARS) }
            SettingsRow("person.2.fill", L("Partage"), sharedWithCount?.let(::sharingText), colors.purple, divider = false) { onOpen(SettingsDestination.SHARING) }
        }
        FormSection(L("Application")) {
            SettingsRow("doc.text.fill", L("Version & changelog"), version, colors.indigo) { onOpen(SettingsDestination.CHANGELOG) }
            SettingsRow(
                "envelope.fill",
                L("Nous écrire"),
                L("Signaler un problème ou proposer une idée"),
                colors.pink,
                divider = false,
                opensPage = false,
            ) { onOpen(SettingsDestination.FEEDBACK) }
        }
    }
}

/** What the subscription gives. Before the server said, the offer itself, so the row is never bare next to the others. */
private fun subscriptionText(isPremium: Boolean?) = when (isPremium) {
    true -> L("Scans illimités")
    false -> L("Aucun abonnement")
    null -> L("Scans illimités et plusieurs caves")
}

private fun sharingText(others: Int) = if (others == 0) L("Non partagée") else L("Partagée avec %lld personnes", others)

@Preview
@Composable
private fun SettingsHomePagePreview() = PreviewSurface { SettingsHomePage("Camille Martin", 2, 1, "v1.0 (1)", true, {}, {}) }
