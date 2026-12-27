package com.polyforms.vinarium.features.settings.components.pages

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.tooling.preview.Preview
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.settings.components.molecules.OccupancyRing
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.molecules.LabeledInfoRow
import com.polyforms.vinarium.shared.components.styles.ActionRow
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.platform.ConfirmationAlert
import com.polyforms.vinarium.shared.platform.FormPage

/** One cellar: its name, its grid and how full it is. Without slots, the number of its bottles. */
@Composable
fun CellarSettingsPage(
    cellar: CellarSummary,
    name: String,
    onName: (String) -> Unit,
    onNameDone: () -> Unit,
    onReconfigure: () -> Unit,
    onDelete: () -> Unit,
    onBack: () -> Unit,
) {
    var isConfirming by remember { mutableStateOf(false) }
    val focus = LocalFocusManager.current
    FormPage(cellar.displayName, onBack) {
        FormSection(L("Nom")) {
            FormRow(divider = false) {
                PlainTextField(name, onName, L("Cave principale"), Modifier.weight(1f), onDone = {
                    focus.clearFocus()
                    onNameDone()
                })
            }
        }
        if (cellar.isOpen) {
            FormSection {
                LabeledInfoRow(L("Rangement"), L("Sans emplacement"), "bottle.pile")
                LabeledInfoRow(L("Stock"), L("%lld bouteilles", cellar.placedCount), "wineglass", divider = false)
            }
        } else {
            FormSection(L("Grille"), L("Choisissez un modèle du commerce ou ajustez les dimensions.")) {
                OccupancyRing(cellar.placedCount, cellar.capacity)
                VinariumDivider()
                LabeledInfoRow(L("Rangées"), "${cellar.rows}", "rectangle.split.1x2")
                LabeledInfoRow(L("Emplacements par rangée"), "${cellar.cols}", "rectangle.split.3x1")
                ActionRow(L("Reconfigurer la cave"), "slider.horizontal.3", onClick = onReconfigure)
            }
        }
        if (!cellar.isPrimary) {
            FormSection(footer = L("Seule une cave vide peut être supprimée.")) {
                ActionRow(L("Supprimer la cave"), "trash", destructive = true) { isConfirming = true }
            }
        }
    }
    if (isConfirming) {
        ConfirmationAlert(L("Supprimer cette cave ?"), null, L("Supprimer"), onDelete) { isConfirming = false }
    }
}

@Preview
@Composable
private fun CellarSettingsPagePreview() = PreviewSurface {
    val cellar = CellarSummary("1", "Garage", isPrimary = false, rows = 6, cols = 8, capacity = 48, placedCount = 31)
    CellarSettingsPage(cellar, "Garage", {}, {}, {}, {}, {})
}
