package com.polyforms.vinarium.features.wines.components.molecules

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.AttachmentImages
import com.polyforms.vinarium.features.wines.BeverageAttachment
import com.polyforms.vinarium.features.wines.WineDetailFixtures
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry

/** A photo or the first page of a PDF. The file's name stays available to TalkBack. */
@Composable
fun AttachmentThumbnail(attachment: BeverageAttachment, modifier: Modifier = Modifier, side: Dp = 53.dp) {
    val isPDF = attachment.contentType == "application/pdf"
    var picture by remember(attachment.id) { mutableStateOf(AttachmentImages.cached(attachment.id)) }
    var isLoading by remember(attachment.id) { mutableStateOf(picture == null && (attachment.isImage || isPDF)) }
    val isStill = LocalInspectionMode.current
    LaunchedEffect(attachment.id) {
        if (!isLoading || isStill) return@LaunchedEffect
        picture = AttachmentImages.image(attachment)
        isLoading = false
    }
    val shape = RoundedCornerShape(11.dp)
    val colors = Vinarium.colors
    Box(
        modifier.size(side).clip(shape).background(colors.secondaryBackground).border(0.5.dp, colors.separator, shape).clearAndSetSemantics { contentDescription = attachment.fileName },
        contentAlignment = Alignment.Center,
    ) {
        val image = picture
        when {
            image != null -> Image(image.asImageBitmap(), null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
            isLoading && !isStill -> CircularProgressIndicator(Modifier.size(18.dp), color = colors.secondaryLabel, strokeWidth = 2.dp)
            else -> Icon(Symbol(if (attachment.isImage) "photo" else "doc.text"), null, Modifier.size(26.dp), tint = colors.secondaryLabel)
        }
        if (isPDF) Text(
            "PDF", Modifier.align(Alignment.BottomEnd).padding(4.dp).background(colors.red, RoundedCornerShape(3.dp)).padding(horizontal = 3.dp, vertical = 1.dp),
            fontSize = 8.sp, lineHeight = 10.sp, fontWeight = FontWeight.Bold, color = Color.White,
        )
    }
}

/** A day's attachments in the unfolded history: a tap opens one, a long press deletes it. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun AttachmentShelf(
    attachments: List<BeverageAttachment>,
    /** False on a housemate's bottle: their files are readable, not editable. */
    canEdit: Boolean,
    modifier: Modifier = Modifier,
    onOpen: (BeverageAttachment) -> Unit = {},
    onDelete: (BeverageAttachment) -> Unit = {},
) {
    Row(modifier.horizontalScroll(rememberScrollState()), Arrangement.spacedBy(7.dp)) {
        for (attachment in attachments) key(attachment.id) {
            var showsMenu by remember { mutableStateOf(false) }
            Box {
                AttachmentThumbnail(attachment, Modifier.combinedClickable(null, null, onLongClick = { showsMenu = canEdit }) { onOpen(attachment) })
                MenuEntries(listOf(MenuEntry.Item(L("Supprimer"), "trash", destructive = true) { onDelete(attachment) }), showsMenu) { showsMenu = false }
            }
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun AttachmentShelfPreview() = PreviewSurface { AttachmentShelf(WineDetailFixtures.complete.attachments, true, Modifier.padding(16.dp)) }
