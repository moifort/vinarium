package com.polyforms.vinarium.features.onboarding.components.pages

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.ProminentButton
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.ScreenBar

@Composable
fun SummaryPage(
    firstName: String,
    rows: Int,
    cols: Int,
    zones: Int,
    isSubmitting: Boolean,
    onSubmit: () -> Unit,
    onBack: () -> Unit,
) {
    val capacity = rows * cols
    Column(Modifier.fillMaxSize().navigationBarsPadding()) {
        ScreenBar(L("Résumé"), leading = { ToolbarIconButton(L("Retour"), "chevron.left", enabled = !isSubmitting, onClick = onBack) })
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(vertical = 16.dp)) {
            Column(
                Modifier.fillMaxWidth().padding(vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Icon(Symbol("wineglass.fill"), null, Modifier.size(52.dp), tint = Vinarium.colors.accent)
                Text(L("%lld", capacity), style = Vinarium.type.largeTitle.copy(fontSize = 44.sp, lineHeight = 52.sp), color = Vinarium.colors.label)
                Text(
                    if (capacity > 1) L("bouteilles au total") else L("bouteille au total"),
                    style = Vinarium.type.subheadline,
                    color = Vinarium.colors.secondaryLabel,
                )
            }
            FormSection(L("Récapitulatif"), modifier = Modifier.padding(top = 16.dp)) {
                SummaryRow("person.fill", L("Prénom"), firstName)
                SummaryRow("square.grid.3x3", L("Rangées"), "$rows")
                SummaryRow("rectangle.split.3x1", L("Emplacements par rangée"), "$cols")
                SummaryRow("thermometer.medium", L("Zones de température"), "$zones")
                SummaryRow("square.stack.3d.up.fill", L("Capacité totale"), L("%lld bouteilles", capacity), isLast = true)
            }
        }
        ProminentButton(L("Terminer"), Modifier.padding(16.dp), isBusy = isSubmitting, onClick = onSubmit)
    }
}

/** The last row is the total: its value is the one in bold. */
@Composable
private fun SummaryRow(symbol: String, title: String, value: String, isLast: Boolean = false) {
    FormRow(divider = !isLast) {
        Icon(Symbol(symbol), null, Modifier.size(22.dp), tint = Vinarium.colors.accent)
        Text(title, Modifier.weight(1f), style = Vinarium.type.body, color = Vinarium.colors.label)
        Text(value, Modifier.widthIn(max = 200.dp), textAlign = TextAlign.End, style = if (isLast) Vinarium.type.headline else Vinarium.type.body, color = Vinarium.colors.secondaryLabel)
    }
}

@Preview
@Composable
private fun SummaryPagePreview() = PreviewSurface { SummaryPage("Camille", 12, 6, 2, isSubmitting = false, {}, {}) }
