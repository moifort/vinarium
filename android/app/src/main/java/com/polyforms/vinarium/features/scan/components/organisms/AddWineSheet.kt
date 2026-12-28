package com.polyforms.vinarium.features.scan.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

/** How a wine gets in, chosen on the sheet and acted on once it is closed. */
sealed interface AddWineSource {
    data object Camera : AddWineSource

    /** A photo of several bottles, read in one go. */
    data object Several : AddWineSource
    data object Library : AddWineSource
    data class Words(val text: String) : AddWineSource
}

/** The server takes up to 300 characters: past that, typing stops rather than the scan failing. */
private const val LONGEST_DESCRIPTION = 300

/** The sheet behind the bar's add button: one bottle, a whole batch or a photo already taken, then the wine named in words (`AddWineSheet.swift`). */
@Composable
fun AddWineSheet(description: String, hasCamera: Boolean, onDescription: (String) -> Unit, onClose: () -> Unit, onPick: (AddWineSource) -> Unit) {
    val colors = Vinarium.colors
    fun search() {
        if (description.isNotBlank()) onPick(AddWineSource.Words(description.trim()))
    }
    Column(Modifier.fillMaxWidth().imePadding().navigationBarsPadding().padding(20.dp), Arrangement.spacedBy(20.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            ToolbarIconButton(L("Fermer"), "xmark", onClick = onClose)
            Text(L("Ajouter un vin"), Modifier.semantics { heading() }, style = Vinarium.type.title3.copy(fontWeight = FontWeight.SemiBold), color = colors.label, maxLines = 1)
        }
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp)) {
            // The camera tiles show only where there is a camera.
            if (hasCamera) {
                Tile(L("Une bouteille"), "bottle.fill") { onPick(AddWineSource.Camera) }
                Tile(L("Plusieurs bouteilles"), "tab.wines.fill") { onPick(AddWineSource.Several) }
            }
            Tile(L("Toutes les photos"), "photo.on.rectangle") { onPick(AddWineSource.Library) }
            if (!hasCamera) Spacer(Modifier.weight(2f))
        }
        PlainTextField(description, { onDescription(it.take(LONGEST_DESCRIPTION)) }, L("Saisir le nom du vin"), Modifier.fillMaxWidth(), imeAction = ImeAction.Search, onDone = ::search) { field ->
            Row(
                Modifier.fillMaxWidth().heightIn(min = 60.dp).background(colors.secondaryGroupedBackground, RoundedCornerShape(18.dp)).padding(horizontal = 16.dp),
                Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
            ) {
                Icon(Symbol("character.cursor.ibeam"), null, Modifier.size(24.dp), tint = colors.label)
                Box(Modifier.weight(1f)) { field() }
                if (description.isNotBlank()) Icon(Symbol("arrow.right.circle.fill"), L("Rechercher"), Modifier.size(28.dp).plainClickable(onClick = ::search), tint = colors.accent)
            }
        }
    }
}

@Composable
private fun RowScope.Tile(title: String, symbol: String, onClick: () -> Unit) = Column(
    Modifier.weight(1f).heightIn(min = 116.dp).clip(RoundedCornerShape(16.dp)).background(Vinarium.colors.secondaryGroupedBackground).clickable(role = Role.Button, onClick = onClick).padding(8.dp),
    Arrangement.spacedBy(8.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
) {
    Icon(Symbol(symbol), null, Modifier.height(39.dp).width(34.dp), tint = Vinarium.colors.label)
    Text(title, style = Vinarium.type.footnote, color = Vinarium.colors.label, textAlign = TextAlign.Center, maxLines = 2)
}

@Preview
@Composable
private fun AddWineSheetPreview() = PreviewSurface { AddWineSheet("", true, {}, {}) {} }
