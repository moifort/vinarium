package com.polyforms.vinarium.features.cellar.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ActionWorking
import com.polyforms.vinarium.shared.components.atoms.LocalActionWorking
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.atoms.WorkingRing
import com.polyforms.vinarium.shared.components.styles.Chevron
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.ProminentButton
import com.polyforms.vinarium.shared.components.styles.RoundedTextField
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.SheetBar
import com.polyforms.vinarium.shared.platform.blocksTouches

/** First step of a new cellar: the name that tells it apart from the others. */
@Composable
fun CellarNamePage(name: String, onName: (String) -> Unit, onNext: () -> Unit, onClose: () -> Unit) {
    val focus = remember { FocusRequester() }
    val isFilled = name.isNotBlank()
    LaunchedEffect(Unit) { focus.requestFocus() }
    Column(Modifier.fillMaxSize().navigationBarsPadding().imePadding()) {
        SheetBar(L("Nouvelle cave"), leading = { ToolbarIconButton(L("Annuler"), "xmark", onClick = onClose) })
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(16.dp), Arrangement.spacedBy(8.dp)) {
            Text(L("Comment s'appelle cette cave ?"), Modifier.semantics { heading() }, style = Vinarium.type.title.copy(fontWeight = FontWeight.Bold), color = Vinarium.colors.label)
            Text(L("Une cave par meuble ou par pièce."), style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel)
            RoundedTextField(name, onName, L("Garage, placard, maison de campagne…"), Modifier.padding(top = 16.dp), focusRequester = focus, onDone = { if (isFilled) onNext() })
        }
        ProminentButton(L("Continuer"), Modifier.padding(16.dp), enabled = isFilled, onClick = onNext)
    }
}

/** Second step: a place without slots, created at once, or a grid whose model and dimensions come next. */
@Composable
fun CellarLayoutPage(cellarName: String, /** The cellar without slots is being created. */ isCreating: Boolean, onOpen: () -> Unit, onGrid: () -> Unit, onBack: () -> Unit) = Column(Modifier.fillMaxSize().background(Vinarium.colors.groupedBackground).navigationBarsPadding()) {
    SheetBar(L("Nouvelle cave"), leading = { ToolbarIconButton(L("Retour"), "chevron.left", enabled = !isCreating, onClick = onBack) })
    Text(L("Quel rangement ?"), Modifier.padding(start = 32.dp, end = 32.dp, top = 12.dp, bottom = 14.dp).semantics { heading() }, style = Vinarium.type.title2.copy(fontWeight = FontWeight.Bold), color = Vinarium.colors.label)
    FormSection(modifier = Modifier.blocksTouches(isCreating)) {
        ActionWorking(isCreating) {
            FormRow(onClick = onOpen) { Choice("bottle.pile", L("Sans emplacement"), L("Créer directement « %@ »", cellarName)) { if (LocalActionWorking.current) WorkingRing() } }
        }
        FormRow(divider = false, onClick = onGrid) { Choice("square.grid.3x3", L("Avec emplacements"), L("Choisir un modèle ou définir les dimensions")) { Chevron() } }
    }
}

@Composable
private fun RowScope.Choice(symbol: String, title: String, caption: String, accessory: @Composable () -> Unit) {
    Icon(Symbol(symbol), null, Modifier.size(26.dp), tint = Vinarium.colors.accent)
    Column(Modifier.weight(1f).padding(vertical = 4.dp), Arrangement.spacedBy(2.dp)) {
        Text(title, style = Vinarium.type.body.copy(fontWeight = FontWeight.Medium), color = Vinarium.colors.label)
        Text(caption, style = Vinarium.type.caption, color = Vinarium.colors.secondaryLabel)
    }
    accessory()
}

@Preview
@Composable
private fun CellarNamePagePreview() = PreviewSurface { CellarNamePage("Garage", {}, {}, {}) }

@Preview
@Composable
private fun CellarLayoutPagePreview() = PreviewSurface { CellarLayoutPage("Garage", false, {}, {}, {}) }
