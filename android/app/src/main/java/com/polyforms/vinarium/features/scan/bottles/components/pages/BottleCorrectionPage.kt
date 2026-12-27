package com.polyforms.vinarium.features.scan.bottles.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.fill
import com.polyforms.vinarium.features.scan.bottles.BottleCorrection
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.bottles.DetectedWine
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanSheet
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanTitle
import com.polyforms.vinarium.features.scan.bottles.components.organisms.WineLink
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.features.wines.components.organisms.WineHeroScene
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry

private val HERO = 300.dp

/** Names a bottle the photo read wrong or could not read. The bottle and its landscape are redrawn as the words change. */
@Composable
fun BottleCorrectionPage(wine: DetectedWine, isKept: Boolean, onCancel: () -> Unit, /** Drops the line, or takes it back. */ onToggle: () -> Unit, onSave: (BottleCorrection) -> Unit) {
    val colors = Vinarium.colors
    var draft by remember { mutableStateOf(BottleCorrection.of(wine.label)) }
    val hero = remember(draft) { WineDetailContent.Hero.of(wine.copy(label = draft.applied(wine.label)).look) }
    BottleScanSheet(
        HERO, { WineHeroScene(hero, HERO, bottleHeight = 200.dp, bottleTop = 58.dp) },
        leading = { ToolbarIconButton(L("Annuler"), "xmark", onClick = onCancel) },
        trailing = {
            Box(Modifier.size(44.dp).background(if (draft.isValid) colors.wineButton else colors.fill, CircleShape).plainClickable(draft.isValid) { onSave(draft) }, Alignment.Center) {
                Icon(Symbol("checkmark"), L("Enregistrer"), Modifier.size(24.dp), tint = if (draft.isValid) Color.White else colors.tertiaryLabel)
            }
        },
        dock = { Spacer(Modifier.navigationBarsPadding()) },
    ) {
        BottleScanTitle(if (wine.isNamed) L("Corriger la bouteille") else L("Identifier la bouteille"))
        Column(Modifier.padding(top = 22.dp).fillMaxWidth().background(colors.secondaryBackground, RoundedCornerShape(20.dp)).padding(start = 16.dp)) {
            TypeRow(draft.type) { draft = draft.copy(type = it) }
            TextRow(L("Nom"), draft.name, L("Obligatoire")) { draft = draft.copy(name = it) }
            TextRow(draft.type.producerLabel, draft.producer, L("Facultatif")) { draft = draft.copy(producer = it) }
            if (draft.type == BeverageType.WINE) TextRow(L("Millésime"), draft.vintage, L("Facultatif"), KeyboardType.Number) { typed -> draft = draft.copy(vintage = typed.filter { it in '0'..'9' }.take(4)) }
        }
        if (draft.type == BeverageType.WINE) Row(Modifier.padding(top = 18.dp).fillMaxWidth(), Arrangement.spacedBy(7.dp)) {
            for (color in WineColor.entries) ColorChoice(color, color == draft.color, Modifier.weight(1f)) { draft = draft.copy(color = color) }
        }
        if (wine.isNamed) WineLink(if (isKept) L("Écarter ce lot") else L("Rétablir ce lot"), Modifier.padding(top = 18.dp), onClick = onToggle)
    }
}

@Composable
private fun TypeRow(type: BeverageType, onChange: (BeverageType) -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    Row(Modifier.fillMaxWidth().heightIn(min = 55.dp).plainClickable { isOpen = true }.padding(end = 15.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        Text(L("Type"), Modifier.weight(1f), style = Vinarium.type.callout, color = Vinarium.colors.label)
        Box {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(type.label, style = Vinarium.type.callout, color = Vinarium.colors.wineInk)
                Icon(Symbol("chevron.down"), null, Modifier.size(18.dp), tint = Vinarium.colors.wineInk)
            }
            MenuEntries(BeverageType.entries.map { choice -> MenuEntry.Item(choice.label, checked = choice == type) { onChange(choice) } }, isOpen) { isOpen = false }
        }
    }
}

@Composable
private fun TextRow(title: String, value: String, hint: String, keyboard: KeyboardType = KeyboardType.Text, onChange: (String) -> Unit) {
    val focus = remember { FocusRequester() }
    val keys = LocalFocusManager.current
    VinariumDivider()
    // The whole row brings the keyboard.
    Row(Modifier.fillMaxWidth().heightIn(min = 55.dp).plainClickable(role = null) { focus.requestFocus() }.padding(end = 15.dp, top = 13.dp, bottom = 13.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        Text(title, style = Vinarium.type.callout, color = Vinarium.colors.label)
        PlainTextField(
            value, onChange, hint, Modifier.weight(1f).semantics { contentDescription = title }, style = Vinarium.type.callout, keyboardType = keyboard, capitalization = KeyboardCapitalization.Words,
            textAlign = TextAlign.End, focusRequester = focus, onDone = { keys.clearFocus() },
        )
    }
}

@Composable
private fun ColorChoice(color: WineColor, isChosen: Boolean, modifier: Modifier, onChoose: () -> Unit) {
    val colors = Vinarium.colors
    Box(
        modifier.heightIn(min = 44.dp).background(if (isChosen) colors.wineWash else colors.secondaryBackground, CircleShape).then(if (isChosen) Modifier.border(1.dp, colors.wineInk, CircleShape) else Modifier)
            .semantics { selected = isChosen }.plainClickable(onClick = onChoose),
        Alignment.Center,
    ) { FittedText(color.label, Vinarium.type.subheadline.copy(fontWeight = if (isChosen) FontWeight.SemiBold else FontWeight.Normal, color = if (isChosen) colors.wineInk else colors.label)) }
}

@Preview
@Composable
private fun BottleCorrectionPagePreview() = PreviewSurface { BottleCorrectionPage(BottleScanFixtures.shelf[0], true, {}, {}) {} }
