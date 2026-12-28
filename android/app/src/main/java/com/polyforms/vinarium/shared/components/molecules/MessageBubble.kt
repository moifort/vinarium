package com.polyforms.vinarium.shared.components.molecules

import android.content.ClipData
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.platform.LocalClipboard
import androidx.compose.ui.platform.toClipEntry
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry
import kotlinx.coroutines.launch

/** A Messages bubble: a rounded rectangle whose bottom corner, on the side of whoever speaks, flares out into a short tail. */
private class BubbleShape(private val isTailAtEnd: Boolean) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val r = minOf(18 * density.density, size.height / 2)
        val tail = 6 * density.density
        val (w, h) = size.width to size.height
        fun x(v: Float) = if (isTailAtEnd) v else w - v
        return Outline.Generic(Path().apply {
            moveTo(x(r), 0f)
            lineTo(x(w - r), 0f)
            quadraticTo(x(w), 0f, x(w), r)
            lineTo(x(w), h - r)
            cubicTo(x(w), h - r / 2, x(w + tail / 2), h - 2, x(w + tail), h)
            cubicTo(x(w), h + 1, x(w - r / 4), h, x(w - r / 2), h)
            lineTo(x(r), h)
            quadraticTo(x(0f), h, x(0f), h - r)
            lineTo(x(0f), r)
            quadraticTo(x(0f), 0f, x(r), 0f)
            close()
        })
    }
}

/**
 * One line of a conversation, as Messages draws it: the person's own words in a blue bubble on the
 * trailing edge, someone else's in a grey one under their name, their initial beside it. A tap, where
 * one is given, corrects the words; a long press copies them.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun MessageBubble(
    text: String,
    modifier: Modifier = Modifier,
    isMine: Boolean = false,
    sender: String? = null,
    /** Messages names a run of lines once, over its first, and signs it once, beside its last. */
    showsSender: Boolean = true,
    showsAvatar: Boolean = true,
    action: (() -> Unit)? = null,
) {
    val colors = Vinarium.colors
    val clipboard = LocalClipboard.current
    val scope = rememberCoroutineScope()
    var showsMenu by remember { mutableStateOf(false) }
    Row(modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp, if (isMine) Alignment.End else Alignment.Start), Alignment.Bottom) {
        if (isMine) Spacer(Modifier.width(48.dp))
        else Box(Modifier.width(28.dp).clearAndSetSemantics {}) {
            if (showsAvatar) Box(Modifier.size(28.dp).background(if (colors.isDark) Color(0xFF636366) else Color(0xFFAEAEB2), CircleShape), contentAlignment = Alignment.Center) {
                Text((sender?.take(1) ?: "?").uppercase(), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = Color.White)
            }
        }
        Column(Modifier.weight(1f, fill = false), Arrangement.spacedBy(3.dp), if (isMine) Alignment.End else Alignment.Start) {
            if (!isMine && showsSender && sender != null) Text(sender, Modifier.padding(start = 12.dp), style = Vinarium.type.caption, color = colors.secondaryLabel)
            Box {
                Text(
                    text,
                    Modifier.background(if (isMine) colors.blue else if (colors.isDark) Color(0xFF2C2C2E) else Color(0xFFE5E5EA), remember(isMine) { BubbleShape(isMine) })
                        .combinedClickable(null, null, onLongClick = { showsMenu = true }, onLongClickLabel = L("Copier")) { action?.invoke() }
                        .padding(horizontal = 14.dp, vertical = 8.dp),
                    style = Vinarium.type.body, color = if (isMine) Color.White else colors.label,
                )
                MenuEntries(listOf(MenuEntry.Item(L("Copier"), "doc.on.doc") { scope.launch { clipboard.setClipEntry(ClipData.newPlainText(text, text).toClipEntry()) } }), showsMenu) { showsMenu = false }
            }
        }
        if (!isMine) Spacer(Modifier.width(48.dp))
    }
}

/** The bar a comment is typed in, over the keyboard. Clearing the field and sending removes the comment; it stays open until [onSave] is true. */
@Composable
fun MessageComposer(current: String?, onCancel: () -> Unit, onSave: suspend (String?) -> Boolean) {
    val colors = Vinarium.colors
    val focus = remember { FocusRequester() }
    var text by remember { mutableStateOf(current.orEmpty()) }
    var isSaving by remember { mutableStateOf(false) }
    val edited = text.trim().ifEmpty { null }
    val canSave = !isSaving && edited != current?.trim()?.ifEmpty { null }
    LaunchedEffect(Unit) { focus.requestFocus() }
    Row(
        Modifier.fillMaxWidth().background(colors.background.copy(alpha = 0.95f)).padding(horizontal = 12.dp, vertical = 8.dp),
        Arrangement.spacedBy(8.dp), Alignment.Bottom,
    ) {
        ToolbarIconButton(L("Annuler"), "xmark", enabled = !isSaving, onClick = onCancel)
        PlainTextField(text, { if (!isSaving) text = it }, L("Commentaire"), Modifier.weight(1f), singleLine = false, maxLines = 6, focusRequester = focus) { field ->
            Row(
                Modifier.background(colors.background, RoundedCornerShape(22.dp)).border(1.dp, colors.separator, RoundedCornerShape(22.dp)).padding(start = 14.dp, end = 4.dp),
                verticalAlignment = Alignment.Bottom,
            ) {
                Box(Modifier.weight(1f).padding(vertical = 11.dp)) { field() }
                Icon(
                    Symbol("arrow.up.circle.fill"), L("Enregistrer"),
                    Modifier.padding(vertical = 4.dp).size(36.dp).plainClickable(canSave) {
                        isSaving = true
                        // To its end, even once the bar is left.
                        accountScope.launch { if (!onSave(edited)) isSaving = false }
                    },
                    tint = if (canSave) colors.blue else colors.tertiaryLabel,
                )
            }
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun MessageBubblePreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        MessageBubble("Garde-le pour un gigot d’agneau, il est superbe.", sender = "Marie", showsAvatar = false)
        MessageBubble("J'ai adoré ❤️", sender = "Marie", showsSender = false)
        MessageBubble("À carafer deux heures avant.", isMine = true)
    }
}
