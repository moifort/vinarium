package com.polyforms.vinarium.features.settings.components.pages

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.ActionRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.FormPage
import com.polyforms.vinarium.shared.platform.PageExit

@Composable
fun ImportExportPage(
    isWorking: Boolean,
    status: String?,
    error: String?,
    onExport: () -> Unit,
    onImport: () -> Unit,
    onBack: () -> Unit,
    /** False behind the wall: an account without a plan only takes its data out. */
    allowsImport: Boolean = true,
    exit: PageExit = PageExit.BACK,
) {
    val colors = Vinarium.colors
    FormPage(if (allowsImport) L("Importer / Exporter") else L("Exporter"), onBack, exit) {
        FormSection(
            L("Exporter"),
            L("Génère un fichier JSON contenant l'ensemble de tes vins, placements en cave, dégustations, recommandations, cadeaux et historique."),
        ) { ActionRow(L("Exporter mes données"), "square.and.arrow.up", enabled = !isWorking, onClick = onExport) }
        if (allowsImport) FormSection(
            L("Importer"),
            L("Remplace l'intégralité de tes données par celles du fichier sélectionné. Cette action est irréversible."),
        ) { ActionRow(L("Importer un fichier JSON"), "square.and.arrow.down", enabled = !isWorking, onClick = onImport) }
        (error ?: status)?.let {
            FormSection { Text(it, Modifier.padding(16.dp), style = Vinarium.type.body, color = if (error != null) colors.red else colors.green) }
        }
        if (isWorking) {
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = colors.secondaryLabel) }
        }
    }
}

@Preview
@Composable
private fun ImportExportPagePreview() = PreviewSurface { ImportExportPage(false, "Export terminé.", null, {}, {}, {}) }
