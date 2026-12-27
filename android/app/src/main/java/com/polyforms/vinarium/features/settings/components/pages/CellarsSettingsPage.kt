package com.polyforms.vinarium.features.settings.components.pages

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.settings.components.molecules.SettingsRow
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.ActionRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.FormPage

/** Every cellar of the household, and the way to add one. */
@Composable
fun CellarsSettingsPage(
    cellars: List<CellarSummary>?,
    error: String?,
    onOpen: (CellarSummary) -> Unit,
    onAdd: () -> Unit,
    onRefresh: suspend () -> Unit,
    onBack: () -> Unit,
) {
    FormPage(L("Caves"), onBack, onRefresh = onRefresh) {
        when {
            cellars != null -> {
                if (cellars.isNotEmpty()) {
                    FormSection {
                        cellars.forEachIndexed { index, cellar ->
                            SettingsRow(
                                cellar.filledSymbol,
                                cellar.displayName,
                                if (cellar.isOpen) {
                                    L("%lld bouteilles", cellar.placedCount)
                                } else {
                                    L("%lld / %lld bouteilles", cellar.placedCount, cellar.capacity)
                                },
                                Vinarium.colors.brown,
                                divider = index < cellars.lastIndex,
                            ) { onOpen(cellar) }
                        }
                    }
                }
                FormSection(footer = L("Une cave par meuble ou par pièce. Plusieurs caves sont incluses dans Vinarium Premium.")) {
                    ActionRow(L("Ajouter une cave"), "plus", onClick = onAdd)
                }
            }
            error != null -> FormSection(footer = error, footerIsError = true) {}
            else -> Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = Vinarium.colors.secondaryLabel)
            }
        }
    }
}

@Preview
@Composable
private fun CellarsSettingsPagePreview() = PreviewSurface {
    CellarsSettingsPage(
        listOf(
            CellarSummary("1", null, isPrimary = true, rows = 6, cols = 8, capacity = 48, placedCount = 31),
            CellarSummary("2", "Placard", isPrimary = false, isOpen = true, placedCount = 12),
        ),
        null, {}, {}, {}, {},
    )
}
