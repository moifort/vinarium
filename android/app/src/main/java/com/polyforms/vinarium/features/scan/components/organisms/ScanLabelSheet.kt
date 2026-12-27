package com.polyforms.vinarium.features.scan.components.organisms

import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.platform.SheetBar

/** The photo the bottle was read from, whole, to check what the label says. */
@Composable
fun ScanLabelSheet(photo: ImageBitmap, onClose: () -> Unit) = Column(Modifier.fillMaxWidth().fillMaxHeight(0.95f).navigationBarsPadding()) {
    SheetBar(L("Étiquette"), leading = { ToolbarIconButton(L("Fermer"), "xmark", onClick = onClose) })
    Box(Modifier.fillMaxSize().padding(16.dp), Alignment.Center) {
        Image(photo, L("Étiquette"), Modifier.aspectRatio(photo.width.toFloat() / photo.height, matchHeightConstraintsFirst = photo.height > photo.width * 1.6f).clip(RoundedCornerShape(16.dp)), contentScale = ContentScale.Fit)
    }
}

@Preview
@Composable
private fun ScanLabelSheetPreview() = PreviewSurface { ScanLabelSheet(ImageBitmap(300, 400)) {} }
