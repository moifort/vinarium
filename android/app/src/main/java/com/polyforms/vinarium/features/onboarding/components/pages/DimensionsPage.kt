package com.polyforms.vinarium.features.onboarding.components.pages

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.onboarding.OnboardingLimits
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.ProminentButton
import com.polyforms.vinarium.shared.components.styles.SegmentedControl
import com.polyforms.vinarium.shared.components.styles.Stepper
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.ScreenBar

@Composable
fun DimensionsPage(
    rows: Int,
    cols: Int,
    zones: Int,
    onRows: (Int) -> Unit,
    onCols: (Int) -> Unit,
    onZones: (Int) -> Unit,
    onNext: () -> Unit,
    onBack: () -> Unit,
    nextTitle: String = L("Continuer"),
    isBusy: Boolean = false,
) {
    Column(Modifier.fillMaxSize().navigationBarsPadding()) {
        ScreenBar(L("Dimensions"), leading = { ToolbarIconButton(L("Retour"), "chevron.left", enabled = !isBusy, onClick = onBack) })
        Column(
            Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            FormSection(L("Dimensions de la cave"), L("Les rangées sont étiquetées de A à Z (26 au maximum).")) {
                StepperRow(L("Rangées"), "$rows (A → ${'A' + (rows - 1).coerceAtLeast(0)})", rows, 1..OnboardingLimits.MAX_ROWS, onChange = onRows)
                StepperRow(L("Emplacements par rangée"), "$cols", cols, 1..OnboardingLimits.MAX_COLS, divider = false, onChange = onCols)
            }
            FormSection(
                L("Zones de température"),
                L("Nombre de compartiments à températures indépendantes de votre cave."),
            ) {
                SegmentedControl(
                    (1..OnboardingLimits.MAX_ZONES).toList(),
                    zones,
                    Int::toString,
                    Modifier.fillMaxWidth().padding(12.dp),
                    onSelect = onZones,
                )
            }
            FormSection {
                FormRow(divider = false) {
                    Text(L("Capacité totale"), Modifier.weight(1f), style = Vinarium.type.body, color = Vinarium.colors.label)
                    Text(L("%lld emplacements", rows * cols), Modifier.widthIn(max = 200.dp), textAlign = TextAlign.End, style = Vinarium.type.headline, color = Vinarium.colors.secondaryLabel)
                }
            }
        }
        ProminentButton(nextTitle, Modifier.padding(16.dp), isBusy = isBusy, onClick = onNext)
    }
}

@Composable
private fun StepperRow(title: String, value: String, count: Int, range: IntRange, divider: Boolean = true, onChange: (Int) -> Unit) {
    FormRow(divider = divider) {
        Column(Modifier.weight(1f)) {
            Text(title, style = Vinarium.type.body, color = Vinarium.colors.label)
            Text(value, style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel)
        }
        Stepper(count, range, less = "$title, ${(count - 1).coerceIn(range)}", more = "$title, ${(count + 1).coerceIn(range)}", onChange = onChange)
    }
}

@Preview
@Composable
private fun DimensionsPagePreview() = PreviewSurface { DimensionsPage(12, 6, 2, {}, {}, {}, {}, {}) }
