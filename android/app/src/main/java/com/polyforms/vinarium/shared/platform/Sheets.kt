package com.polyforms.vinarium.shared.platform

import androidx.activity.compose.LocalActivity
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.dismiss
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.scan.bottles.content
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * `.sheet(item:)`: `content` rises over the whole app, rounded at the top, for as long as there is an
 * item; Back and a swipe down ask `onDismiss` to take the item away. It is as tall as what it holds.
 * Only the caller removes it: it slides out once the item is gone, whoever took it. Another item is
 * another sheet, and starts afresh.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun <T : Any> Sheet(item: T?, onDismiss: () -> Unit, ground: Color = Vinarium.colors.groupedBackground, content: @Composable (T) -> Unit) {
    // Kept while the sheet slides out, so it does not leave empty.
    var shown by remember { mutableStateOf(item) }
    val state = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val focus = LocalFocusManager.current
    LaunchedEffect(item) {
        if (item != null) {
            focus.clearFocus()
            shown = item
            state.show()
        } else if (shown != null) {
            try {
                state.hide()
            } finally {
                shown = null
            }
        }
    }
    val kept = item ?: shown ?: return
    ModalBottomSheet(
        onDismiss,
        sheetState = state,
        containerColor = ground,
        shape = RoundedCornerShape(topStart = 38.dp, topEnd = 38.dp),
        dragHandle = null,
    ) {
        Box(Modifier.fillMaxWidth().statusBarsPadding().blocksTouches(item == null)) { key(kept) { content(kept) } }
    }
}

/** `.sheet(isPresented:)`. */
@Composable
fun Sheet(isPresented: Boolean, onDismiss: () -> Unit, ground: Color = Vinarium.colors.groupedBackground, content: @Composable () -> Unit) =
    Sheet(if (isPresented) Unit else null, onDismiss, ground) { content() }

/** `.fullScreenCover(item:)`: the whole screen, no swipe, its own way out; Back asks for `onDismiss`. */
@Composable
fun <T : Any> FullScreenCover(item: T?, onDismiss: () -> Unit, content: @Composable (T) -> Unit) {
    var shown by remember { mutableStateOf(item) }
    val visibility = remember { MutableTransitionState(false) }
    if (item != null) shown = item
    visibility.targetState = item != null
    if (item == null && visibility.isIdle && !visibility.currentState) shown = null
    val kept = shown ?: return
    Dialog(onDismiss, DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
        AnimatedVisibility(visibility, enter = slideInVertically { it }, exit = slideOutVertically { it }) {
            Box(Modifier.fillMaxSize().background(Vinarium.colors.background).blocksTouches(item == null)) { key(kept) { content(kept) } }
        }
    }
}

/**
 * The bar of a sheet: its leading button, a centred title, the trailing buttons, a little lower than
 * a page's.
 */
@Composable
fun SheetBar(title: String? = null, subtitle: String? = null, leading: @Composable () -> Unit = {}, trailing: @Composable RowScope.() -> Unit = {}) {
    Box(Modifier.fillMaxWidth().height(72.dp).padding(horizontal = 16.dp)) {
        Box(Modifier.align(Alignment.CenterStart)) { leading() }
        Column(Modifier.align(Alignment.Center).padding(horizontal = 56.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            if (title != null) {
                Text(title, Modifier.semantics { heading() }, style = Vinarium.type.headline, color = Vinarium.colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            if (subtitle != null) {
                Text(subtitle, style = Vinarium.type.caption, color = Vinarium.colors.secondaryLabel, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
        Row(Modifier.align(Alignment.CenterEnd), horizontalArrangement = Arrangement.spacedBy(8.dp), content = trailing)
    }
}

/** `.alert` with its OK alone. */
@Composable
fun MessageAlert(title: String, message: String?, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        confirmButton = { TextButton(onDismiss) { Text(L("OK")) } },
        title = { Text(title, style = Vinarium.type.title3) },
        text = message?.let { { Text(it, style = Vinarium.type.subheadline) } },
    )
}

/** `.confirmationDialog`: one irreversible action in red, and the way out. */
@Composable
fun ConfirmationAlert(title: String, message: String?, confirm: String, onConfirm: () -> Unit, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        confirmButton = {
            TextButton({
                onDismiss()
                onConfirm()
            }) { Text(confirm, color = Vinarium.colors.red) }
        },
        dismissButton = { TextButton(onDismiss) { Text(L("Annuler")) } },
        title = { Text(title, style = Vinarium.type.title3) },
        text = message?.let { { Text(it, style = Vinarium.type.subheadline) } },
    )
}

@Preview
@Composable
private fun SheetBarPreview() = PreviewSurface {
    SheetBar("Ajouter", "Cave principale", leading = { ToolbarIconButton("Fermer", "xmark") {} })
}

/** `.alert` with something to do and a way to leave things as they are. */
@Composable
fun ChoiceAlert(title: String, message: String?, confirm: String, onConfirm: () -> Unit, dismiss: String = L("Annuler"), onDismiss: () -> Unit) = AlertDialog(
    onDismissRequest = onDismiss,
    confirmButton = {
        TextButton({
            onDismiss()
            onConfirm()
        }) { Text(confirm) }
    },
    dismissButton = { TextButton(onDismiss) { Text(dismiss) } },
    title = { Text(title, style = Vinarium.type.title3) },
    text = message?.let { { Text(it, style = Vinarium.type.subheadline) } },
)

/** White icons in the status bar for as long as a dark picture stands under it, whatever the appearance. */
@Composable
fun LightStatusBar() {
    val view = LocalView.current
    val window = (view.parent as? DialogWindowProvider)?.window ?: LocalActivity.current?.window ?: return
    DisposableEffect(window) {
        val bars = WindowCompat.getInsetsController(window, view)
        val before = bars.isAppearanceLightStatusBars
        bars.isAppearanceLightStatusBars = false
        onDispose { bars.isAppearanceLightStatusBars = before }
    }
}
