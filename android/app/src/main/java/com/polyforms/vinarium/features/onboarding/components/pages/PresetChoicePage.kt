package com.polyforms.vinarium.features.onboarding.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.onboarding.CellarPreset
import com.polyforms.vinarium.features.onboarding.PresetChoice
import com.polyforms.vinarium.features.onboarding.cellarPresets
import com.polyforms.vinarium.features.onboarding.presetSections
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Chevron
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.RoundedTextField
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.ScreenBar

/** The coolers by letter, under the way out for a cellar of one's own. */
@Composable
fun PresetChoicePage(
    presets: List<CellarPreset>,
    onSelect: (PresetChoice) -> Unit,
    onBack: () -> Unit,
    /** A sheet that opens on this step closes instead of going back. */
    backTitle: String = L("Retour"),
    backSymbol: String = "chevron.left",
) {
    val focus = LocalFocusManager.current
    var search by rememberSaveable { mutableStateOf("") }
    val sections = remember(presets, search) { presetSections(presets, search) }
    Column(Modifier.fillMaxSize().navigationBarsPadding().imePadding()) {
        ScreenBar(L("Votre cave"), leading = { ToolbarIconButton(backTitle, backSymbol, onClick = onBack) })
        RoundedTextField(
            search,
            { search = it },
            L("Rechercher (marque, modèle)"),
            Modifier.padding(horizontal = 16.dp, vertical = 8.dp),
            leadingSymbol = "magnifyingglass",
            imeAction = ImeAction.Search,
            onClear = { search = "" },
            onDone = { focus.clearFocus() },
        )
        LazyColumn(Modifier.weight(1f), contentPadding = PaddingValues(top = 8.dp, bottom = 48.dp)) {
            item(key = "custom") {
                FormSection {
                    FormRow(divider = false, onClick = { onSelect(PresetChoice.Custom) }) {
                        Icon(Symbol("slider.horizontal.3"), null, Modifier.size(24.dp), tint = Vinarium.colors.accent)
                        RowText(L("Sur mesure"), L("Je saisis moi-même les dimensions"), Modifier.weight(1f))
                        Chevron()
                    }
                }
            }
            sections.forEach { section ->
                item(key = section.letter) {
                    Text(
                        section.letter,
                        Modifier.padding(start = 32.dp, top = 20.dp, bottom = 6.dp).semantics { heading() },
                        style = Vinarium.type.footnote,
                        color = Vinarium.colors.secondaryLabel,
                    )
                }
                itemsIndexed(section.models, key = { _, preset -> preset.id }) { index, preset ->
                    val isLast = index == section.models.lastIndex
                    val top = if (index == 0) 26.dp else 0.dp
                    val bottom = if (isLast) 26.dp else 0.dp
                    Box(
                        Modifier.padding(horizontal = 16.dp)
                            .clip(RoundedCornerShape(top, top, bottom, bottom))
                            .background(Vinarium.colors.secondaryGroupedBackground),
                    ) {
                        FormRow(divider = !isLast, onClick = { onSelect(PresetChoice.Preset(preset)) }) {
                            RowText(preset.displayName, subtitle(preset), Modifier.weight(1f))
                            Chevron()
                        }
                    }
                }
            }
        }
    }
}

private fun subtitle(preset: CellarPreset): String {
    val zones = if (preset.zones == 1) L("1 zone") else L("%lld zones", preset.zones)
    return L("%lld bouteilles · %@", preset.bottles, zones)
}

@Composable
private fun RowText(title: String, subtitle: String, modifier: Modifier) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(title, style = Vinarium.type.body.copy(fontWeight = FontWeight.Medium), color = Vinarium.colors.label)
        Text(subtitle, style = Vinarium.type.caption, color = Vinarium.colors.secondaryLabel)
    }
}

@Preview
@Composable
private fun PresetChoicePagePreview() = PreviewSurface { PresetChoicePage(cellarPresets, {}, {}) }
