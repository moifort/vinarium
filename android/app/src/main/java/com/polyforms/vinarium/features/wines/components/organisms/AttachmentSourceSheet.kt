package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** Where a file comes from, picked on the sheet and acted on once it is closed. */
enum class AttachmentSource { CAMERA, LIBRARY, FILES }

/** The sheet that opens from the attachment tile: the camera and the phone's photos side by side, any file under them. */
@Composable
fun AttachmentSourceSheet(hasCamera: Boolean, onClose: () -> Unit, onPick: (AttachmentSource) -> Unit) {
    Column(Modifier.fillMaxWidth().navigationBarsPadding().padding(20.dp), Arrangement.spacedBy(20.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            ToolbarIconButton(L("Fermer"), "xmark", onClick = onClose)
            Text(L("Pièce jointe"), Modifier.semantics { heading() }, style = Vinarium.type.title3, color = Vinarium.colors.label, maxLines = 1)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            if (hasCamera) Tile(L("Appareil photo"), "camera") { onPick(AttachmentSource.CAMERA) }
            Tile(L("Toutes les photos"), "photo.on.rectangle") { onPick(AttachmentSource.LIBRARY) }
        }
        Row(
            Modifier.fillMaxWidth().heightIn(min = 60.dp).clip(RoundedCornerShape(18.dp)).background(Vinarium.colors.secondaryBackground)
                .clickable(role = Role.Button) { onPick(AttachmentSource.FILES) }.padding(horizontal = 16.dp),
            Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
        ) {
            Icon(Symbol("doc.badge.plus"), null, Modifier.size(25.dp), tint = Vinarium.colors.label)
            Text(L("Ajouter des fichiers"), style = Vinarium.type.body, color = Vinarium.colors.label)
        }
    }
}

@Composable
private fun Tile(title: String, symbol: String, onClick: () -> Unit) = Column(
    Modifier.size(116.dp).clip(RoundedCornerShape(16.dp)).background(Vinarium.colors.secondaryBackground).clickable(role = Role.Button, onClick = onClick).padding(8.dp),
    Arrangement.spacedBy(8.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
) {
    Icon(Symbol(symbol), null, Modifier.size(28.dp), tint = Vinarium.colors.label)
    Text(title, style = Vinarium.type.footnote, color = Vinarium.colors.label, textAlign = TextAlign.Center, maxLines = 2)
}

@Preview
@Composable
private fun AttachmentSourceSheetPreview() = PreviewSurface { AttachmentSourceSheet(true, {}) {} }
